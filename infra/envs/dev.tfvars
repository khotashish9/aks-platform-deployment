environment = "dev"
project     = "myapp"
location    = "centralindia"

# Entra ID group object IDs (platform admins). Get with: az ad group show -g "<name>" --query id -o tsv
admin_group_object_ids = []

acr_sku             = "Standard"
system_node_vm_size = "Standard_D2s_v5"
user_node_vm_size   = "Standard_D2s_v5"
user_node_min       = 1
user_node_max       = 3

app_namespace       = "myapp"
app_service_account = "myapp"
