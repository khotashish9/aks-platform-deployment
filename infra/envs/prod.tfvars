environment = "prod"
project     = "myapp"
location    = "centralindia"

admin_group_object_ids = []

# Pin the version in prod and upgrade deliberately (check: az aks get-versions -l centralindia -o table)
# kubernetes_version = "1.31"

acr_sku             = "Premium"
system_node_vm_size = "Standard_D2s_v5"
user_node_vm_size   = "Standard_D4s_v5"
user_node_min       = 3
user_node_max       = 10
enable_defender     = true
log_retention_days  = 90

# Images are built once in dev and promoted (az acr import) into the prod registry
promote_from_environment = "dev"

app_namespace       = "myapp"
app_service_account = "myapp"
