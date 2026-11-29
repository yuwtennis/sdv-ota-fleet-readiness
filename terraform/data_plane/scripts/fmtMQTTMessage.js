
function fmtMQTTMessage(message, metadata) {
    // Simple validation.  Raise exception if not valid JSON and send it to dlq
    try {
        const data = JSON.parse(message.data);
        data.publish_received_at = new Date(data.publish_received_at).toISOString();
        data.timestamp = new Date(data.timestamp).toISOString();

        message.data = JSON.stringify(data);
    } catch (e) {
        throw new Error("Invalid JSON message:" + message.data );
    }

    return message;
}