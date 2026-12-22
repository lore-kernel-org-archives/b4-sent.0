From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Date: Tue, 22 Dec 2026 23:19:44 +0300
Subject: [PATCH 1/2] drm/dp_mst: Bound the size of remote I2C sideband
 requests
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261222-dp-mst-i2c-len-v1-1-1566eb2224e5@protonmail.com>
References: <20261222-dp-mst-i2c-len-v1-0-1566eb2224e5@protonmail.com>
In-Reply-To: <20261222-dp-mst-i2c-len-v1-0-1566eb2224e5@protonmail.com>
To: Lyude Paul <lyude@redhat.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: =?utf-8?q?Ville_Syrj=C3=A4l=C3=A4?= <ville.syrjala@linux.intel.com>, 
 Sam McNally <sammc@chromium.org>, Imre Deak <imre.deak@intel.com>, 
 Wayne Lin <Wayne.Lin@amd.com>, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797970802; l=4168;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=QE/w00Ia3S+emj7UiXgXGSn/4TMdzCwcSMMKicnoQRM=;
 b=0EBRZ1FYnRtpgLXuzcUregedTYs79L32NA2tYtljgJ9aPreioRQEgplg+P4qKe+xzUBmMDlZz
 5HU9lWAuq71B6fpYvzbdgCzoFrdcLejtSYFgPaGomRDQxRZLsH95f6S
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

remote_i2c_read_ok() and remote_i2c_write_ok() only check that each
message is at most 255 bytes. drm_dp_encode_sideband_req() then writes
the whole request into the 256 byte txmsg->msg[] without a bound and
stores its length in the u8 txmsg->cur_len.

A REMOTE_I2C_READ request is 4 bytes, plus 3 bytes and the data for
each write, so two 255 byte writes make it 520 bytes long. That runs
past msg[] into the rest of struct drm_dp_sideband_msg_tx and over the
dst pointer. Three such writes (778 bytes) go past the end of the
struct, which is 768 bytes on 64-bit. A REMOTE_I2C_WRITE is 4 bytes
plus the data, so with 252 to 255 data bytes cur_len wraps and the
message is sent truncated, and above 252 the copy also runs past msg[].

remote_i2c_read_ok() also allows 4 writes, but the encoder keeps only 2
bits of the count, so such a request is sent without its writes.

The messages come straight from i2c_transfer() on the MST port's I2C
adapter, so anyone who can open its /dev/i2c-N can send them. That is
root by default, but ddcutil's udev rule gives the logged-in user access
to the I2C buses of display devices, which includes this one.

Reject requests that encode to more than 255 bytes, and lower
DP_REMOTE_I2C_READ_MAX_TRANSACTIONS to 3. None of these requests could
be sent correctly before.

Fixes: ad7f8a1f9ced ("drm/helper: add Displayport multi-stream helper (v0.6)")
Fixes: adb48b269856 ("drm/dp_mst: Support remote i2c writes")
Cc: stable@vger.kernel.org
Signed-off-by: Eren Özen <erenozen@protonmail.com>
---
 drivers/gpu/drm/display/drm_dp_mst_topology.c | 19 +++++++++++++++++--
 include/drm/display/drm_dp_mst_helper.h       |  3 ++-
 2 files changed, 19 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/display/drm_dp_mst_topology.c b/drivers/gpu/drm/display/drm_dp_mst_topology.c
index 7ce9e212770a..f3d39f1fbd35 100644
--- a/drivers/gpu/drm/display/drm_dp_mst_topology.c
+++ b/drivers/gpu/drm/display/drm_dp_mst_topology.c
@@ -5804,8 +5804,16 @@ void drm_dp_mst_topology_mgr_destroy(struct drm_dp_mst_topology_mgr *mgr)
 }
 EXPORT_SYMBOL(drm_dp_mst_topology_mgr_destroy);
 
+/*
+ * A remote I2C request is encoded into the 256 byte txmsg->msg[] buffer and
+ * its length is kept in the u8 txmsg->cur_len, so it must not exceed 255 bytes.
+ */
+#define DP_REMOTE_I2C_MAX_REQ_SIZE 255
+
 static bool remote_i2c_read_ok(const struct i2c_msg msgs[], int num)
 {
+	/* request type, port/count, read address and read length */
+	int size = 4;
 	int i;
 
 	if (num - 1 > DP_REMOTE_I2C_READ_MAX_TRANSACTIONS)
@@ -5815,23 +5823,30 @@ static bool remote_i2c_read_ok(const struct i2c_msg msgs[], int num)
 		if (msgs[i].flags & I2C_M_RD ||
 		    msgs[i].len > 0xff)
 			return false;
+		/* address, length and flags of each write */
+		size += 3 + msgs[i].len;
 	}
 
+	if (size > DP_REMOTE_I2C_MAX_REQ_SIZE)
+		return false;
+
 	return msgs[num - 1].flags & I2C_M_RD &&
 		msgs[num - 1].len <= 0xff;
 }
 
 static bool remote_i2c_write_ok(const struct i2c_msg msgs[], int num)
 {
+	/* request type, port, address and length, then the data */
+	int max_len = DP_REMOTE_I2C_MAX_REQ_SIZE - 4;
 	int i;
 
 	for (i = 0; i < num - 1; i++) {
 		if (msgs[i].flags & I2C_M_RD || !(msgs[i].flags & I2C_M_STOP) ||
-		    msgs[i].len > 0xff)
+		    msgs[i].len > max_len)
 			return false;
 	}
 
-	return !(msgs[num - 1].flags & I2C_M_RD) && msgs[num - 1].len <= 0xff;
+	return !(msgs[num - 1].flags & I2C_M_RD) && msgs[num - 1].len <= max_len;
 }
 
 static int drm_dp_mst_i2c_read(struct drm_dp_mst_branch *mstb,
diff --git a/include/drm/display/drm_dp_mst_helper.h b/include/drm/display/drm_dp_mst_helper.h
index 27658bfb5001..f01d384ea61c 100644
--- a/include/drm/display/drm_dp_mst_helper.h
+++ b/include/drm/display/drm_dp_mst_helper.h
@@ -377,7 +377,8 @@ struct drm_dp_remote_dpcd_write {
 	u8 *bytes;
 };
 
-#define DP_REMOTE_I2C_READ_MAX_TRANSACTIONS 4
+/* the write transaction count is a 2 bit field */
+#define DP_REMOTE_I2C_READ_MAX_TRANSACTIONS 3
 struct drm_dp_remote_i2c_read {
 	u8 num_transactions;
 	u8 port_number;

-- 
2.56.1

