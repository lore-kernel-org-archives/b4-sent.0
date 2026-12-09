From: Bin Luo <luob87709@gmail.com>
To: Benson Leung <bleung@chromium.org>, 
 Abhishek Pandit-Subedi <abhishekpandit@chromium.org>, 
 Jameson Thies <jthies@google.com>, 
 Andrei Kuchynski <akuchynski@chromium.org>, 
 Tzung-Bi Shih <tzungbi@kernel.org>
Cc: chrome-platform@lists.linux.dev, linux-usb@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH v2] platform/chrome: cros_typec_altmode: drop lock before
 typec_altmode_vdm()
Date: Wed, 09 Dec 2026 13:02:31 +0800
Message-ID: <20261209050231.387-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796792551; l=3421;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=Jxh3s5UrcZCuMms2bXREydkCJWIX0P18lfr0n0EDeGA=;
 b=1bNyKZk1O7HsJOWaGo3GaYC3CEaCGLYzFQzeU5XgLgGuGviramCo8cfu4pPURXsuAjlKFeDhy
 IxfrG+HjXWHAsFaV1vhSwlHtby65bALje7p0Ky3FfZRRRyt7PB95UPl
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

cros_typec_altmode_work() holds &data->lock across typec_altmode_vdm(),
which invokes the partner altmode driver's .vdm() callback (e.g.
dp_altmode_vdm()) and acquires &dp->lock. Meanwhile, dp_altmode_work()
holds &dp->lock when sending a VDM via dp_altmode_configure_vdm() ->
typec_altmode_vdm() -> cros_typec_altmode_vdm(), which acquires
&adata->lock.

This creates an ABBA lock inversion between &adata->lock and &dp->lock,
caught by lockdep in QEMU KVM KUnit testing with typec_displayport bound:

  WARNING: possible circular locking dependency detected
  kworker/3:2/60 is trying to acquire lock:
  ffff88800a577cf8 (&adata->lock){+.+.}-{4:4}, at: cros_typec_altmode_vdm+0x2cb/0x650
  but task is already holding lock:
  ffff88800a5774b8 (&dp->lock){+.+.}-{4:4}, at: dp_altmode_work+0x96/0x7e0
  -> #1 (&dp->lock):
         dp_altmode_vdm+0x64/0x5b0
         cros_typec_altmode_work+0xd4/0x270
  -> #0 (&adata->lock):
         cros_typec_altmode_vdm+0x2cb/0x650
         dp_altmode_configure_vdm+0x144/0x1f0
         dp_altmode_work+0x60e/0x7e0

Snapshot header, vdo_size, and up to VDO_MAX_OBJECTS VDO words (when
vdo_data is non-NULL and vdo_size > 1) into a local stack array under
&data->lock, clear the fields, and unlock &data->lock before calling
typec_altmode_vdm().

Fixes: dbb3fc0ffa95 ("platform/chrome: cros_ec_typec: Displayport support")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v2:
- Drop patches 2/3 and 3/3 as partner altmode work teardown is already
  addressed by an existing in-review patch.
- Copy VDO payload into a local u32 vdo_data[VDO_MAX_OBJECTS] array
  (clamped to ARRAY_SIZE(vdo_data)) instead of a single u32, as suggested
  by Andrei Kuchynski.
- Drop the unrelated Fixes tag for commit 3b00be26b16a and keep only
  the Fixes tag for commit dbb3fc0ffa95.

 drivers/platform/chrome/cros_typec_altmode.c | 27 +++++++++++++++-----
 1 file changed, 21 insertions(+), 6 deletions(-)

diff --git a/drivers/platform/chrome/cros_typec_altmode.c b/drivers/platform/chrome/cros_typec_altmode.c
index 0d06fb2a7d0b..f94340b643f8 100644
--- a/drivers/platform/chrome/cros_typec_altmode.c
+++ b/drivers/platform/chrome/cros_typec_altmode.c
@@ -41,18 +41,33 @@ static void cros_typec_altmode_work(struct work_struct *work)
 {
 	struct cros_typec_altmode_data *data =
 		container_of(work, struct cros_typec_altmode_data, work);
+	u32 header;
+	u32 vdo_data[VDO_MAX_OBJECTS] = { 0 };
+	u8 vdo_size;
+	bool has_vdo;
 
 	mutex_lock(&data->lock);
-
-	if (typec_altmode_vdm(data->alt, data->header, data->vdo_data,
-			      data->vdo_size))
-		dev_err(&data->alt->dev, "VDM 0x%x failed\n", data->header);
-
+	header = data->header;
+	vdo_size = data->vdo_size;
+	has_vdo = data->vdo_data && vdo_size > 1;
+	if (has_vdo) {
+		size_t nr_vdos = min_t(size_t, vdo_size - 1,
+				       ARRAY_SIZE(vdo_data));
+
+		memcpy(vdo_data, data->vdo_data, nr_vdos * sizeof(u32));
+		vdo_size = nr_vdos + 1;
+	}
 	data->header = 0;
 	data->vdo_data = NULL;
 	data->vdo_size = 0;
-
 	mutex_unlock(&data->lock);
+
+	if (!header)
+		return;
+
+	if (typec_altmode_vdm(data->alt, header, has_vdo ? vdo_data : NULL,
+			      vdo_size))
+		dev_err(&data->alt->dev, "VDM 0x%x failed\n", header);
 }
 
 static int cros_typec_altmode_enter(struct typec_altmode *alt, u32 *vdo)
-- 
2.43.0


