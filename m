From: Dave Airlie <airlied@redhat.com>
Subject: [PATCH v4 0/2] nova/nouveau: add configs/module options to control
 binding behaviour
Date: Thu, 03 Dec 2026 14:21:10 +1000
Message-Id: <20261203-nova-nouveau-gsp-v4-0-eb3e5e111968@redhat.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33NwQ7CIAyA4VcxnMXQrnPMk+9hPCBUx8FhwBHNs
 neX7aTReGnyN+nXUSSOnpPYrUYROfvkQ1+C1ithO9NfWHpXWqDCLQC0sg/ZlDFkNoO8pJsEdda
 NRmo1kyhnt8hn/1jIw7F059M9xOfyIcO8/YNlkEqSdYwnSwAV7iO7ztw3NlzFrGV8E7D6IWARa
 tYWG2N0XddfQvUu0A+hKgIDkaKmdey2H8I0TS+9XPidNQEAAA==
X-Change-ID: 20261119-nova-nouveau-gsp-10f8782498e4
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Alexandre Courbot <acourbot@nvidia.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 nova-gpu@lists.linux.dev, Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2006; i=airlied@redhat.com;
 h=from:subject:message-id; bh=MZkvzd5iXf9ug/YIl7dnOhRpEvCWTPVy8CHuyLdGDEk=;
 b=kA0DAAoBDHTzWXnEhr4ByyZiAGsQ7jyjqOVD5MbY9TtWleewx1/gSt60WzWwLzxaTxIQwopLR
 YkCMwQAAQoAHRYhBBCm2R2hsFvSn23rrAx081l5xIa+BQJrEO48AAoJEAx081l5xIa+GKYP/03f
 3TIYXiRq7HkmB5+VxtIatjQpNfDPhm6crrhgB7qVkI7Vh9auWVNX7MDnFj2O56kMcp5H8ZkDpNI
 hPL/vhLIbFIGu7qtJEkyOi7FRg68f5aL91pz6G3MXgKX4v/CfPM1tUL+t1/poIqyk4WINhhWsFT
 8ONDQZOrF2FU1hgm6V0p0MAbTp4K+8f53/pH2IPAHYjWPxpIAi8cRY0YNOSAYcuna3rjiExhsW6
 WeoMEhuENKud7hazb7NAhPhzw8e4Th1c+FZWd8ygXOl9DEgssR9BldHQEQRqTns09jNeee3E08p
 DwKfaButwTJBdi7jpW/OTsfPFA3+wS5+W25I9ShCqYg99WQC5Eyp9wrX0vOlncpMyE/HFIlz6wB
 vpCmIueS+BYFBXHJKJsHWA38U1mQc6Jbb5T1gcxL/C4Q16gHUmTLyPectAk2IxEieyU4G5oLNEn
 a+Zpy13QBMvpsFJNVwnwXTkWwA55+d3jkrDoJSAnMHCA05rlXbO4ohdcuOhVwxu1bbEtSGr2bhS
 w4Yr6fVkdYkTwexghyMZ4EjqP3WjV0NEuGcbgyBWqif8WGL+N2YuOJFTFPLkUSLkiObOS3AYnBd
 ObXcts3hCbOJnJ91872vr9HYdVS3szpjvwRjHMz0GU0K0emlH9ZA8a/HIxUk1GeXUmtzajYxL+d
 zCAjf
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
Dave Airlie (2):
      drm/nouveau: leave GSP-capable GPUs to nova-core when requested
      nova-core: only bind to GPUs when explicitly requested

 drivers/gpu/drm/nouveau/include/nvkm/core/pci.h   |  6 +-
 drivers/gpu/drm/nouveau/nouveau_drm.c             | 10 +++-
 drivers/gpu/drm/nouveau/nvkm/engine/device/base.c | 67 ++++++++++++++++++-----
 drivers/gpu/drm/nouveau/nvkm/engine/device/pci.c  | 11 +++-
 drivers/gpu/nova-core/Kconfig                     | 21 +++++++
 drivers/gpu/nova-core/driver.rs                   |  4 ++
 drivers/gpu/nova-core/nova_core.rs                | 24 ++++++++
 7 files changed, 124 insertions(+), 19 deletions(-)
---
base-commit: bf3cac4a67a95ccd99763cf6e367fcbff93e0142
change-id: 20261119-nova-nouveau-gsp-10f8782498e4

Best regards,
-- 
Dave Airlie <airlied@redhat.com>

