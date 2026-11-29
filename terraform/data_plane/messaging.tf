
# Bigquery Table
resource "google_bigquery_dataset" "sdv_ota_fleet_readiness" {
  dataset_id = "sdv_ota_fleet_readiness"
  location   = var.region_name
}

resource "google_bigquery_table" "vehicle_telemetry" {
  dataset_id          = google_bigquery_dataset.sdv_ota_fleet_readiness.dataset_id
  table_id            = "raw_vehicle_telemetry"
  deletion_protection = false
  time_partitioning {
    type  = "DAY"
    field = "publish_received_at"
  }
  # Based on doc. pub_props and client_attrs are skipped since they are not set.
  # https://docs.emqx.com/en/emqx/latest/develop/data-integration/rule-sql-events-and-fields.html
  # Some fields are added by looking at actual data
  schema = <<EOF
[
  {
    "name": "publish_received_at",
    "type": "TIMESTAMP",
    "mode": "NULLABLE",
    "description": "Time when PUBLISH message reaches EMQX (unit: ms)"
  },
  {
    "name": "clientid",
    "type": "STRING",
    "mode": "NULLABLE",
    "description": "Client ID of the publisher"
  },
  {
    "name": "qos",
    "type": "INT64",
    "mode": "NULLABLE",
    "description": "QoS level"
  },
  {
    "name": "topic",
    "type": "STRING",
    "mode": "NULLABLE",
    "description": "QoS level"
  },
  {
    "name": "peerhost",
    "type": "STRING",
    "mode": "NULLABLE",
    "description": "Client IP Address"
  },
  {
    "name": "username",
    "type": "STRING",
    "mode": "NULLABLE",
    "description": "Username of the publisher"
  },
  {
    "name": "payload",
    "type": "STRING",
    "mode": "NULLABLE",
    "description": "MQTT payload"
  },
  {
    "name": "event",
    "type": "STRING",
    "mode": "NULLABLE",
    "description": "Event type sent from client"
  },
  {
    "name": "metadata",
    "type": "RECORD",
    "mode": "NULLABLE",
    "description": "Event metadata",
    "fields": [
      {
        "name": "rule_id",
        "type": "STRING",
        "mode": "NULLABLE",
        "description": "Id of the rule"
      },
      {
        "name": "namespace",
        "type": "STRING",
        "mode": "NULLABLE",
        "description": "Id of the rule"
      }
    ]
  },
  {
    "name": "peername",
    "type": "STRING",
    "mode": "NULLABLE",
    "description": "Client name"
  },
  {
    "name": "timestamp",
    "type": "TIMESTAMP",
    "mode": "NULLABLE",
    "description": "Timestamp (unit: ms)"
  },
  {
    "name": "node",
    "type": "STRING",
    "mode": "NULLABLE",
    "description": "Node where the event is triggered"
  },
  {
    "name": "id",
    "type": "STRING",
    "mode": "NULLABLE",
    "description": "MQTT message ID"
  },
  {
    "name": "flags",
    "type": "RECORD",
    "mode": "NULLABLE",
    "description": "Flags",
    "fields": [
      {
        "name": "retain",
        "type": "BOOL",
        "mode": "NULLABLE",
        "description": "Whether the message was retained or not"
      },
      {
        "name": "dup",
        "type": "BOOL",
        "mode": "NULLABLE",
        "description": "Whether it was duplicate message or not"
      }
    ]
  }
]
  EOF
}

resource "google_bigquery_table_iam_member" "push_subscription_by_pubsub_sa" {
  dataset_id = google_bigquery_dataset.sdv_ota_fleet_readiness.dataset_id
  member     = "serviceAccount:service-${var.project.number}@gcp-sa-pubsub.iam.gserviceaccount.com"
  role       = "roles/bigquery.dataEditor"
  table_id   = google_bigquery_table.vehicle_telemetry.table_id
  depends_on = [
    google_bigquery_table.vehicle_telemetry
  ]
}

# Pub sub w/ bigquery subscription
resource "google_pubsub_topic" "vehicle_state_topic" {
  name = "vehicle-state-topic"

}

# DLQ
resource "google_pubsub_topic" "vehicle_state_topic_dlq" {
  name = "vehicle-state-topic-dlq"
}

# NOTES
# Schema evolution considerations
# Casual approach w data governance of vehicle state.
# Cloud side is responsible for the data quality.
resource "google_pubsub_subscription" "vehicle_state_topic_bq_sub" {
  name  = "${google_pubsub_topic.vehicle_state_topic.name}-sub"
  topic = google_pubsub_topic.vehicle_state_topic.id

  bigquery_config {
    table               = "${google_bigquery_table.vehicle_telemetry.project}.${google_bigquery_table.vehicle_telemetry.dataset_id}.${google_bigquery_table.vehicle_telemetry.table_id}"
    use_table_schema    = true
    drop_unknown_fields = true
  }

  dead_letter_policy {
    dead_letter_topic     = google_pubsub_topic.vehicle_state_topic_dlq.id
    max_delivery_attempts = 5
  }

  message_transforms {
    javascript_udf {
      code          = file("${path.module}/scripts/fmtMQTTMessage.js")
      function_name = "fmtMQTTMessage"
    }
  }
}

resource "google_pubsub_subscription" "vehicle_state_topic_bq_dlq_sub" {
  name  = "${google_pubsub_topic.vehicle_state_topic.name}-dlq-sub"
  topic = google_pubsub_topic.vehicle_state_topic_dlq.id
}