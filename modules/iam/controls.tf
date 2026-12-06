# GENERATED COPY of modules/_shared/controls.tf. Edit that file, then run `make sync`.

# Shared control-toggle logic, copied into every module that implements
# CIS controls.

locals {
  # Controls owned by this module (local.owned_controls is declared in each
  # module's main.tf). Anything not explicitly switched off is on.
  ctl = { for id in local.owned_controls : id => lookup(var.context.controls, id, true) }
}
