# sdv-ota-fleet-readiness

This is the code base for the ota [project](https://yuwlab.com/projects/ota-fleet-readiness/) for my portfolio.

## Components

```markdown
.
├── charts
│   ├── data_plane
│   ├── pki
│   └── vehicle
├── scripts
├── sdvotafleetreadiness
├── terraform
│   └── data_plane
└── tests
    └── integration
```

- `charts` contains helm charts for deployment
  - `data_plane` contains the components of the data plane in the cloud
  - `pki` contains certificates that is needed for cloud and vehicle side
  - `vehicle` contains apps for the vehicle side 
- `scripts` contains convenient scripts for deployment
- `sdvotafleetreadiness` contains the source code of the service which is in python
- `terraform` contains terraform code for cloud deployment
- `tests` contains unit tests and integration tests

## Deployment lifecycle

### Init
#### 1.Cloud setup

```shell
cd terraform
terraform init
terraform plan
terraform apply
```

#### 2.EMQX setup

```shell
gcloud container clusters get-credentials data-plane-cluster --zone asia-northeast1-a
cd ../
make deploy-cloud
```

#### 3.Generate and sign certificate
EMQX ([doc](https://docs.emqx.com/en/emqx/latest/guides/access-control/authn/x509.html#initialize-client-attributes-from-certificate-subject-alternative-names)) requires the subjectAltName to be set to the UUID of the device

here, [urn](https://developer.mozilla.org/ja/docs/Web/URI/Reference/Schemes/urn) is used to identify the device for this purpose


```shell
make enroll-cred
```

#### 4.Setup connector to send message from EMQX to Google Cloud Pubsub
The key will be used to connect emqx and the pubsub.

Follow the [doc](https://docs.emqx.com/en/cloud/latest/data_integration/gcp_pubsub.html#stream-mqtt-data-into-gcp-pub-sub). 

```shell
# Create service account key
gcloud iam service-accounts keys create sa-key.json \
  --iam-account data-broker-pubsub-write@$(gcloud config get project).iam.gserviceaccount.com
```

Use port-forwarding to connect to the EMQX pod.

```shell
kubectl port-forward svc/emqx-dashboard 18083:18083 -n data-plane
```

#### Local vehicle setup

1. Create VM

```shell
# Create local VM
sudo sh vm-init.sh

# Get kubeconfig
IPV4_ADDR=$(sudo virsh domifaddr vehicle | grep ipv4 | cut -f 15 -d ' ')
scp sdv@${IPV4_ADDR%\/*}:/etc/rancher/k3s/k3s.yaml .
sed -i "s|127.0.0.1|${IPV4_ADDR%\/*}|"  k3s.yaml
```
2.Deploy apps
```shell
make deploy-vehicle
```

### Test

```shell
# Subscribe on terminal 1
docker run --rm emqx/mqttx-cli:latest mqttx sub -t 'vehicles/vehicle-ebd0f954-082a-438d-beea-0850826d5908/state' -h data-broker-listener.sdv.yuwlab.com -p 1883

# Publish on terminal 2
kubectl exec -n vehicle mosquitto-deployment-8596fc79f6-4p4w2 -- mosquitto_pub  -h localhost -t local/state -m "test"
```

### Teardown

```shell
make clean-all
```