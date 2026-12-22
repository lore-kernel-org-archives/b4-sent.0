From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Date: Tue, 22 Dec 2026 21:48:52 +0300
Subject: [PATCH 3/4] drm/dp: Reject SMBus block reads on the DP and MST I2C
 adapters
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261222-dp-i2c-10bit-v1-3-f08a46b7f6ee@protonmail.com>
References: <20261222-dp-i2c-10bit-v1-0-f08a46b7f6ee@protonmail.com>
In-Reply-To: <20261222-dp-i2c-10bit-v1-0-f08a46b7f6ee@protonmail.com>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jani Nikula <jani.nikula@intel.com>, Thierry Reding <treding@nvidia.com>, 
 Alex Deucher <alexander.deucher@amd.com>
Cc: Tom Chung <chiahsuan.chung@amd.com>, dri-devel@lists.freedesktop.org, 
 linux-i2c@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797965332; l=3096;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=M6rfpAvxoXtuaUKY7vu16/VP44ryHzHCX5xTn1ZZK+o=;
 b=VLep1f253K+sGD7zDQfKOOWRHs/XJnTAnVm/PS8GdRmsIVYTszyG5KaJDlrCrEsRer2HRtnYC
 Ub2kR129jh4D5GHjDK0qkazyal2BCd6LoYUteCJ1qxqbaj/mfQe8DE/
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_dp_i2c_functionality() and drm_dp_mst_i2c_functionality() report
I2C_FUNC_SMBUS_READ_BLOCK_DATA and I2C_FUNC_SMBUS_BLOCK_PROC_CALL. The
i2c core emulates both with a read message that has I2C_M_RECV_LEN set,
which asks the bus driver to read the length byte first and then that
many more bytes. Neither transfer function handles I2C_M_RECV_LEN, so
both read only the length byte and the caller gets the length followed
by zeros.

Stop reporting the two flags. The i2c core and i2c-dev don't check them
before passing an I2C_M_RECV_LEN message to the adapter, so also return
-EOPNOTSUPP for such messages. Nothing in drivers/gpu/drm does SMBus
block reads on these buses.

Fixes: 88759686c702 ("drm/dp: Allow registering AUX channels as I2C busses")
Fixes: ad7f8a1f9ced ("drm/helper: add Displayport multi-stream helper (v0.6)")
Signed-off-by: Eren Özen <erenozen@protonmail.com>
---
 drivers/gpu/drm/display/drm_dp_helper.c       | 6 +++---
 drivers/gpu/drm/display/drm_dp_mst_topology.c | 6 +++---
 2 files changed, 6 insertions(+), 6 deletions(-)

diff --git a/drivers/gpu/drm/display/drm_dp_helper.c b/drivers/gpu/drm/display/drm_dp_helper.c
index e7047cc6c9a1..84b5fbb9315e 100644
--- a/drivers/gpu/drm/display/drm_dp_helper.c
+++ b/drivers/gpu/drm/display/drm_dp_helper.c
@@ -1877,9 +1877,7 @@ EXPORT_SYMBOL(drm_dp_read_sink_count);
 
 static u32 drm_dp_i2c_functionality(struct i2c_adapter *adapter)
 {
-	return I2C_FUNC_I2C | I2C_FUNC_SMBUS_EMUL |
-	       I2C_FUNC_SMBUS_READ_BLOCK_DATA |
-	       I2C_FUNC_SMBUS_BLOCK_PROC_CALL;
+	return I2C_FUNC_I2C | I2C_FUNC_SMBUS_EMUL;
 }
 
 static void drm_dp_i2c_msg_write_status_update(struct drm_dp_aux_msg *msg)
@@ -2159,6 +2157,8 @@ static int drm_dp_i2c_xfer(struct i2c_adapter *adapter, struct i2c_msg *msgs,
 	for (i = 0; i < num; i++) {
 		if ((msgs[i].flags & I2C_M_TEN) || msgs[i].addr > 0x7f)
 			return -EINVAL;
+		if (msgs[i].flags & I2C_M_RECV_LEN)
+			return -EOPNOTSUPP;
 	}
 
 	dp_aux_i2c_transfer_size = clamp(dp_aux_i2c_transfer_size, 1, DP_AUX_MAX_PAYLOAD_BYTES);
diff --git a/drivers/gpu/drm/display/drm_dp_mst_topology.c b/drivers/gpu/drm/display/drm_dp_mst_topology.c
index 9f5bfbf749a7..e571e75e9542 100644
--- a/drivers/gpu/drm/display/drm_dp_mst_topology.c
+++ b/drivers/gpu/drm/display/drm_dp_mst_topology.c
@@ -5946,6 +5946,8 @@ static int drm_dp_mst_i2c_xfer(struct i2c_adapter *adapter,
 	for (i = 0; i < num; i++) {
 		if ((msgs[i].flags & I2C_M_TEN) || msgs[i].addr > 0x7f)
 			return -EINVAL;
+		if (msgs[i].flags & I2C_M_RECV_LEN)
+			return -EOPNOTSUPP;
 	}
 
 	mstb = drm_dp_mst_topology_get_mstb_validated(mgr, port->parent);
@@ -5967,9 +5969,7 @@ static int drm_dp_mst_i2c_xfer(struct i2c_adapter *adapter,
 
 static u32 drm_dp_mst_i2c_functionality(struct i2c_adapter *adapter)
 {
-	return I2C_FUNC_I2C | I2C_FUNC_SMBUS_EMUL |
-	       I2C_FUNC_SMBUS_READ_BLOCK_DATA |
-	       I2C_FUNC_SMBUS_BLOCK_PROC_CALL;
+	return I2C_FUNC_I2C | I2C_FUNC_SMBUS_EMUL;
 }
 
 static const struct i2c_algorithm drm_dp_mst_i2c_algo = {

-- 
2.56.1

