From: Dave Airlie <airlied@redhat.com>
Subject: [PATCH v5 0/3] nova/nouveau: add configs/module options to control
 binding behaviour
Date: Mon, 07 Dec 2026 10:56:16 +1000
Message-Id: <20261207-nova-nouveau-gsp-v5-0-44e7c28a72a5@redhat.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33PwW7CMAwG4FdBOS9T7DhtymnvMXFIE0NzWIsSi
 ECo707ay5iodrH0W/Jn+yEyp8hZ7HcPkbjEHKexBvOxE35w44llDDULVNgAQCfHqbharoXdVZ7
 yWYI62tYidZZJ1LFz4mO8reT3oeYh5suU7uuGAkv3H6yAVJJ8YOw9AWj8ShwGd/n0049YtIIvA
 uoNAatg2HpsnbPGmDdBvwq0IegqMBAparvAoXkT6FdAtXUDLUKv2fDyZmP/CPM8PwFq8y04dwE
 AAA==
X-Change-ID: 20261119-nova-nouveau-gsp-10f8782498e4
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Alexandre Courbot <acourbot@nvidia.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 nova-gpu@lists.linux.dev, Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2396; i=airlied@redhat.com;
 h=from:subject:message-id; bh=bG+uMCF47qnbJrSR4++m8iDKrGPCbp1eryK843py4B0=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrFgQ2w9lBkJ9breT3XgPJa8QkgLxsDbKNP9mFt
 NXFKG4olB+JAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCaxYENgAKCRAMdPNZecSG
 vpnxD/4wV7ArsC/moSl9ug2MZG9k/wXKez4iJ531Z2hMDL+1qkvK8iCA0cHGTFoJ4QFqcYhNfrl
 FwTm60/Hq3EDsnqh+19DYrL8xxUGU5H+qvT1sByu+8yDSN24ymSni+4KNvkByTlCgp58ZUSXCA4
 TYrAxkuiCl3fQohv25iBe8MoARyqkD6FIppYSnKbi0h79K2hoCXIJF8aCWh7X6jAlq+UHQvRyJX
 DRTolmzK6t06Ur9plS9J253uwzlqlsWg0737TDTzPlcuKc0ID7MBGIgyzyTi6neaYYmARsiBytd
 yXqFt/2pTRBPUm7BtQsRzNsUzIZj7fzmBPWJecboyEVxv8EZnF65qFTciwd28w6dDk5fiFffENW
 +iL2ZEsbxwX16zSTlphXBcgwc2v1Df8MIXXthcJFSOM9wZLeUWlfnKlHiXHc7ww2ozm9rXqcrlK
 EwGu2Eghf1Z+4KH1w/sEIoOmROiMHRP7Pvv9qao7mrkLHxEeQHnpYmhEvXqLmJpb8Y/ZUEuqQ2X
 jglea2OcU3jMJM/X/rNqwC0Oi6+kYKhHBKDcngvjZ+lSW+gRDQqVqo/hpSHjYycCw4fSAAfmpAp
 IY6Qa2LpNfx+/w8hhP9+8X88MpS2ehFVQJKIVbvH/ZXu9nFjiV+wOioNK7GHZDTyg2+ruB2+Rag
 DQnNtLaKrebrxoQ==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

We want to be able to build both nova and nouveau and maintain the
status quo for now of nouveau binding to all GSP enabled GPUs.

In the future we may suggest switching the default to nova, but
for now the default is to let users use command line options for testing
and developers building their own kernel can set the kconfig.

This version isn't exactly what Danilo asked for, but I think it does
the same thing, a single option that is NOVA only, and nouveau still respects
it.

Signed-off-by: Dave Airlie <airlied@redhat.com>
---
Changes in v5:
- change nova msg (John)
- handle ACPI binding for nouveau properly (Sashiko)
- Link to v4: https://lore.kernel.org/r/20261203-nova-nouveau-gsp-v4-0-eb3e5e111968@redhat.com

Changes in v4:
- use a single Kconfig option (Danilo)
- Link to v3: https://lore.kernel.org/r/20261124-nova-nouveau-gsp-v3-0-e1440479ded6@redhat.com

Changes in v3:
- back to single nouveau patch
  - fixes ctor teardown path (Danilo)
  - fixes passing bind_gsp flag (John)
- nova
  - move to using a function (Danilo)
- Link to v2: https://lore.kernel.org/r/20261123-nova-nouveau-gsp-v2-0-5e8c27aa8555@redhat.com

Changes in v2:
- nouveau dtor path is broken, so fix that before adding the new code. (Sashiko)
- Link to v1: https://lore.kernel.org/r/20261119-nova-nouveau-gsp-v1-0-4cde2bc41132@redhat.com

---
Dave Airlie (3):
      drm/nouveau: only apply DSM side effects to bound devices
      drm/nouveau: leave GSP-capable GPUs to nova-core when requested
      nova-core: only bind to GPUs when explicitly requested

 drivers/gpu/drm/nouveau/Kconfig                   | 20 +++++++
 drivers/gpu/drm/nouveau/include/nvkm/core/pci.h   |  6 +-
 drivers/gpu/drm/nouveau/nouveau_acpi.c            | 31 +++++------
 drivers/gpu/drm/nouveau/nouveau_acpi.h            |  2 +
 drivers/gpu/drm/nouveau/nouveau_drm.c             | 21 ++++++-
 drivers/gpu/drm/nouveau/nvkm/engine/device/base.c | 67 ++++++++++++++++++-----
 drivers/gpu/drm/nouveau/nvkm/engine/device/pci.c  | 11 +++-
 drivers/gpu/nova-core/driver.rs                   |  4 ++
 drivers/gpu/nova-core/nova_core.rs                | 22 ++++++++
 9 files changed, 147 insertions(+), 37 deletions(-)
---
base-commit: 113a13cae8c3e8edc0af77df39aa473aef936cf8
change-id: 20261119-nova-nouveau-gsp-10f8782498e4

Best regards,
-- 
Dave Airlie <airlied@redhat.com>

