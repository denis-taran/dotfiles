#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../lib/setup-common.sh"

systemctl show --property=Version --value >/dev/null
sudo -v
install_failure_notifications

count=0
for source in "$LIB_DIR"/../*/*-backup.service.in; do
    unit="$(basename "${source%.in}")"
    if [[ "$(systemctl show --property=LoadState --value "$unit")" == not-found ]]; then
        continue
    fi
    dropin="$UNIT_DIR/$unit.d"
    sudo install -d -m 0755 "$dropin"
    printf '[Unit]\nOnFailure=dotfiles-service-alert@%%n.service\n' |
        sudo tee "$dropin/50-failure-notification.conf" >/dev/null
    sudo chmod 0644 "$dropin/50-failure-notification.conf"
    ((count += 1))
done

sudo systemctl daemon-reload

echo "Failure notifications are enabled for $count installed service(s)."
systemctl --failed --type=service --no-pager
