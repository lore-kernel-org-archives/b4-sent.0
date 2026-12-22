From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Date: Tue, 22 Dec 2026 21:48:50 +0300
Subject: [PATCH 1/4] drm/dp: Reject 10-bit and out-of-range I2C-over-AUX
 addresses
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261222-dp-i2c-10bit-v1-1-f08a46b7f6ee@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797965332; l=1985;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=XdXddmiDLanqGEum6MMRMO+f2/ynr/MivAAo3T1sl08=;
 b=k89BSyzFvqONibs3NdHyExeKnxTYb/Ve+bywpPqudIRy3qiGFB5awdjGF8YkE7iO5u7cf/sU2
 Mg1EDTkSKB/DmskF3x9cjn21Ebz8JPkQQB6XNSYt5JEneQFhxd2WUNd
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_dp_i2c_xfer() copies msgs[i].addr into the I2C-over-AUX request
and ignores I2C_M_TEN, while drm_dp_i2c_functionality() reports
I2C_FUNC_10BIT_ADDR. An I2C-over-AUX request has no way to mark an
address as 10-bit, so a 10-bit access to 0x050 is sent as a plain
access to 0x50, the EDID EEPROM. An address above 0x7f is passed to
the driver's .transfer() hook unchanged. i2c-dev passes the address
and flags of I2C_RDWR messages on unchecked, so userspace can send
both through /dev/i2c-N.

Stop reporting I2C_FUNC_10BIT_ADDR and fail the transfer with -EINVAL
before anything is sent if a message has I2C_M_TEN set or an address
above 0x7f. Nothing in the tree uses such addresses on this adapter.

Fixes: 88759686c702 ("drm/dp: Allow registering AUX channels as I2C busses")
Signed-off-by: Eren Özen <erenozen@protonmail.com>
---
 drivers/gpu/drm/display/drm_dp_helper.c | 8 ++++++--
 1 file changed, 6 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/display/drm_dp_helper.c b/drivers/gpu/drm/display/drm_dp_helper.c
index e623ccb4c1d8..e7047cc6c9a1 100644
--- a/drivers/gpu/drm/display/drm_dp_helper.c
+++ b/drivers/gpu/drm/display/drm_dp_helper.c
@@ -1879,8 +1879,7 @@ static u32 drm_dp_i2c_functionality(struct i2c_adapter *adapter)
 {
 	return I2C_FUNC_I2C | I2C_FUNC_SMBUS_EMUL |
 	       I2C_FUNC_SMBUS_READ_BLOCK_DATA |
-	       I2C_FUNC_SMBUS_BLOCK_PROC_CALL |
-	       I2C_FUNC_10BIT_ADDR;
+	       I2C_FUNC_SMBUS_BLOCK_PROC_CALL;
 }
 
 static void drm_dp_i2c_msg_write_status_update(struct drm_dp_aux_msg *msg)
@@ -2157,6 +2156,11 @@ static int drm_dp_i2c_xfer(struct i2c_adapter *adapter, struct i2c_msg *msgs,
 	if (aux->powered_down)
 		return -EBUSY;
 
+	for (i = 0; i < num; i++) {
+		if ((msgs[i].flags & I2C_M_TEN) || msgs[i].addr > 0x7f)
+			return -EINVAL;
+	}
+
 	dp_aux_i2c_transfer_size = clamp(dp_aux_i2c_transfer_size, 1, DP_AUX_MAX_PAYLOAD_BYTES);
 
 	memset(&msg, 0, sizeof(msg));

-- 
2.56.1

