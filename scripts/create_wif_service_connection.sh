
#!/usr/bin/env bash
# scripts/create_wif_service_connection.sh (same as v1)
set -euo pipefail
: "${ADO_ORG_URL:?}"; : "${ADO_PROJECT:?}"; : "${SYSTEM_ACCESSTOKEN:?}"; : "${ENTRA_APP_CLIENT_ID:?}"; : "${AZURE_TENANT_ID:?}"; : "${AZURE_SUBSCRIPTION_ID:?}"; : "${AZURE_SUBSCRIPTION_NAME:?}"
NEW_SC_NAME=${NEW_SC_NAME:-sc-azure-wif-auto}
AUTH_HEADER="Authorization: Bearer ${SYSTEM_ACCESSTOKEN}"; CONTENT_HEADER="Content-Type: application/json"; BASE_URL="${ADO_ORG_URL}/${ADO_PROJECT}/_apis"
read -r -d '' PAYLOAD << JSON
{ "name": "${NEW_SC_NAME}", "type": "azurerm", "url": "https://management.azure.com/", "authorization": { "scheme": "WorkloadIdentityFederation", "parameters": { "serviceprincipalid": "${ENTRA_APP_CLIENT_ID}", "tenantid": "${AZURE_TENANT_ID}" } }, "data": { "subscriptionId": "${AZURE_SUBSCRIPTION_ID}", "subscriptionName": "${AZURE_SUBSCRIPTION_NAME}", "environment": "AzureCloud", "scopeLevel": "Subscription" }, "isShared": false }
JSON
RESP=$(curl -sS -X POST -H "$AUTH_HEADER" -H "$CONTENT_HEADER" "$BASE_URL/serviceendpoint/endpoints?api-version=7.1-preview.4" -d "$PAYLOAD")
SC_ID=$(echo "$RESP" | jq -r '.id // empty'); ISSUER=$(echo "$RESP" | jq -r '.authorization.parameters.workloadIdentityFederationIssuer // empty'); SUBJECT=$(echo "$RESP" | jq -r '.authorization.parameters.workloadIdentityFederationSubject // empty')
[ -z "$SC_ID" ] && { echo "Failed to create service connection"; echo "$RESP"; exit 1; }
if [[ -n "$ISSUER" && -n "$SUBJECT" ]]; then
  APP_OBJECT_ID=$(az ad app show --id "$ENTRA_APP_CLIENT_ID" --query id -o tsv)
  FC_JSON=$(jq -n --arg name "ado-wif-$SC_ID" --arg issuer "$ISSUER" --arg subject "$SUBJECT" '{name:$name,issuer:$issuer,subject:$subject,audiences:["api://AzureADTokenExchange"]}')
  az ad app federated-credential create --id "$APP_OBJECT_ID" --parameters "$FC_JSON" 1>/dev/null || true
fi
PIPELINE_ID="$SYSTEM_DEFINITIONID"
if [[ -n "$PIPELINE_ID" ]]; then
  AUTH_BODY=$(jq -n --arg id "$SC_ID" --argjson pid "$PIPELINE_ID" '{resource:{id:$id,type:"endpoint"},pipelines:[{id:$pid}]}' )
  curl -sS -X PATCH -H "$AUTH_HEADER" -H "$CONTENT_HEADER" "$BASE_URL/pipelines/pipelinePermissions/endpoint/$SC_ID?api-version=7.1-preview.1" -d "$AUTH_BODY" 1>/dev/null || true
fi
