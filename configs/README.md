# Configs

Copies of the important configuration files from each VM, so the setup is documented and can be rebuilt.

## Layout

One folder per VM; inside it, the **same path as on the VM**:

```
configs/
├── common/        ← identical on every VM (e.g. etc/ssh/sshd_config, netplan template)
├── jump/
├── backup/
├── lb/            ← e.g. lb/etc/nginx/sites-available/lb.conf  =  /etc/nginx/sites-available/lb.conf on lb
├── app1/
├── app2/
├── db/
└── nfs/
```

## Rules

- Replace any secret with a placeholder: `<DB_PASSWORD>`, `<WP_SALT>`.
- When a config changes on a VM, update the copy here in the same step.

*(Folders are created as each VM gets configured.)*
