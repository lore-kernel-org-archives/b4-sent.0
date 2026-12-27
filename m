From: Hugo Sales <hugo@hsal.es>
Subject: [PATCH 0/4] platform/asus: Notify userspace when the XG Mobile
 connector changes
Date: Sun, 27 Dec 2026 22:04:02 +0000
Message-Id: <20261227-asus-wmi-egpu-notify-v1-0-9ff6ad3a6f91@hsal.es>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDQAxA0atI1g1oLAq9SukinWY0QkeZONYi3
 r1jXb7F/xuYRBWDW7FBlEVNx5BRXQpwPYdOUF/ZQCU1FVGLbMnw81aUbkoYxln9F1shR56pZr5
 CTqcoXtf/9v44bek5iJuPF+z7D9erYGd4AAAA
X-Change-ID: 20261227-asus-wmi-egpu-notify-7e2c2fa23aa4
To: Corentin Chary <corentin.chary@gmail.com>, 
 "Luke D. Jones" <luke@ljones.dev>, Denis Benato <denis.benato@linux.dev>, 
 Ahmed Yaseen <yaseen@ghoul.dev>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org, Hugo Sales <hugo@hsal.es>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1455; i=hugo@hsal.es;
 h=from:subject:message-id; bh=pLiPbgns1zmUi655PPmlH7CqFmIYAzDiRJ6E4CxtbJg=;
 b=owJ4nJvAy8zAJVbLU7f+5A3TBYyn1ZIYsg27g1mE3H928dzifVbjN1fI04b9KkMD97SavwV9C
 ycfM1kVfqejlIVBjItBVkyRRfeGJwPLxMkzc4qeL4GZw8oEMoSBi1MAJrKKmeG//8W81hNSHyXE
 bgmsW7/Am+3Ypv4LNxaqHzypuErkl1XtKYZ/Bi5BFopBDW9uZDqXSp/dxHH3Utzkz+6JM5SmfBT
 /oBzIAgAmL0ig
X-Developer-Key: i=hugo@hsal.es; a=openpgp;
 fpr=193D095149CF7E8737B39064D912B0DB205A91C1
X-Endpoint-Received: by B4 Relay for hugo@hsal.es/default with auth_id=1417
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

I have a ROG Flow X13 GV301QH with an XG Mobile, and I want userspace to
react when it is plugged in or unplugged. The firmware sends WMI events for
this, but asus-wmi only logs them as unknown keys and doesn't tell userspace
the egpu_connected attribute changed

Patch 1 ignores the events in the asus-nb-wmi keymap. Patches 2 and 3 are
preparation. Patch 4 makes asus-armoury check the connector on those events
and call sysfs_notify() if its state changed

I interpreted the event codes from this laptop's DSDT, but I don't know if
it varies for other models

Signed-off-by: Hugo Sales <hugo@hsal.es>
---
Hugo Sales (4):
      platform/asus: asus-nb-wmi: Ignore XG Mobile events
      platform/asus: asus-wmi: Let other drivers listen for WMI events
      platform/asus: asus-armoury: Support custom show for read-only groups
      platform/asus: asus-armoury: Notify when the XG Mobile connector changes

 drivers/platform/asus/asus-armoury.c       | 123 ++++++++++++++++++++++++++++-
 drivers/platform/asus/asus-armoury.h       |  11 ++-
 drivers/platform/asus/asus-nb-wmi.c        |   6 ++
 drivers/platform/asus/asus-wmi.c           |  46 ++++++++++-
 include/linux/platform_data/x86/asus-wmi.h |  12 +++
 5 files changed, 190 insertions(+), 8 deletions(-)
---
base-commit: 47c288728a64eb14e1a8f739bcb6309dcb0173e7
change-id: 20261227-asus-wmi-egpu-notify-7e2c2fa23aa4

Best regards,
--  
Hugo Sales <hugo@hsal.es>

