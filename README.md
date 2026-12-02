# linux-server-toolkit

Some bash scripts I use to set up and maintain an Ubuntu server (tested in a VirtualBox VM).

- `scripts/setup.sh` - creates an admin user, sets up SSH with keys only (no root login, no passwords), turns on the ufw firewall, fail2ban and automatic security updates, and installs the cron jobs
- `scripts/backup.sh` - makes a tar.gz backup of some folders and deletes backups older than 7 days
- `scripts/healthcheck.sh` - checks disk, memory, CPU load and if services are running
- `config/maintenance.cron` - runs the backup every night at 2:30 and the health check every 15 min

## How to use

Copy your public SSH key to the server, then:

```
sudo ./scripts/setup.sh <username> ~/id_ed25519.pub
```

Open a new terminal and check that `ssh <username>@<server-ip>` works before you close the old one, otherwise you can lock yourself out.

Useful commands to check everything:

```
sudo ufw status
sudo fail2ban-client status sshd
sudo /usr/local/bin/healthcheck.sh
ls -lh /var/backups/server
```

Some settings can be changed with environment variables, e.g. `SSH_PORT`, `BACKUP_DIR`, `KEEP_DAYS`, `DISK_LIMIT`, `MEM_LIMIT`, `SERVICES`.

## Tests

```
./tests/run-tests.sh
```

GitHub Actions runs shellcheck and the tests on every push.
