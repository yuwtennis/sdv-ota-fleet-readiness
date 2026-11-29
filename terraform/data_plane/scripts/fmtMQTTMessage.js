
// TODO validation of the received message before any transformation happens
function fmtMQTTMessage(message, metadata) {
    const data = JSON.parse(message.data);

    data.publish_received_at = new Date(data.publish_received_at).toISOString();
    data.timestamp = new Date(data.timestamp).toISOString();

    message.data = JSON.stringify(data);
    return message;
}