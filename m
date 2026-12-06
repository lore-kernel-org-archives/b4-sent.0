From: John Iliopoulos <jxftw2424@gmail.com>
Date: Sun, 06 Dec 2026 22:24:41 +0200
Subject: [PATCH 1/3] HID: amd_sfh: Zero-initialize cmd_base in
 amd_stop_all_sensor_v2()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-hp-envy-15-eu0xxx-v1-1-1a989fda86e5@gmail.com>
References: <20261206-hp-envy-15-eu0xxx-v1-0-1a989fda86e5@gmail.com>
In-Reply-To: <20261206-hp-envy-15-eu0xxx-v1-0-1a989fda86e5@gmail.com>
To: Basavaraj Natikar <basavaraj.natikar@amd.com>, 
 Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 Shyam Sundar S K <Shyam-sundar.S-k@amd.com>, 
 Nehal Shah <nehal-bakulchandra.shah@amd.com>
Cc: Basavaraj Natikar <Basavaraj.Natikar@amd.com>, 
 linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 John Iliopoulos <jxftw2424@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796588684; l=1127;
 i=jxftw2424@gmail.com; s=20261206; h=from:subject:message-id;
 bh=oZzusdiPPlJ8OnXGUz7kUOk/fGd7k27AanMzzKmdLBQ=;
 b=5QFxX+ArSfmsJnyHdcrzaVhwwI9oDKUiDNC/BnoGMfMFBO6/bhCZIAqOgdCSissjAk5RV/JTj
 DqWyH005gDOAfvY/m48A0A8Q5XJWg+zmQaqkm+cKL3qJBmCgzrB8N2u
X-Developer-Key: i=jxftw2424@gmail.com; a=ed25519;
 pk=kokTwlnFtTcpG8liv3lGUg+Y2tGGGteb56/A5axd8ps=
X-Endpoint-Received: by B4 Relay for jxftw2424@gmail.com/20261206 with auth_id=1770
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Unlike amd_start_sensor_v2() and amd_stop_sensor_v2(),
amd_stop_all_sensor_v2() does not zero-initialize cmd_base.ul before
populating fields of cmd_base.cmd_v2. As a result, the rsvd1, length,
and mem_type bitfields contain uninitialized stack data when written
to AMD_C2P_MSG0.

Initialize cmd_base.ul to 0 before setting the command fields.

Fixes: f264481ad614 ("HID: amd_sfh: Extend driver capabilities for multi-generation support")
Cc: stable@vger.kernel.org
Signed-off-by: John Iliopoulos <jxftw2424@gmail.com>
---
 drivers/hid/amd-sfh-hid/amd_sfh_pcie.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/hid/amd-sfh-hid/amd_sfh_pcie.c b/drivers/hid/amd-sfh-hid/amd_sfh_pcie.c
index f48a096a6d2b..f70669bb403e 100644
--- a/drivers/hid/amd-sfh-hid/amd_sfh_pcie.c
+++ b/drivers/hid/amd-sfh-hid/amd_sfh_pcie.c
@@ -95,6 +95,7 @@ static void amd_stop_all_sensor_v2(struct amd_mp2_dev *privdata)
 {
 	union sfh_cmd_base cmd_base;
 
+	cmd_base.ul = 0;
 	cmd_base.cmd_v2.cmd_id = STOP_ALL_SENSORS;
 	cmd_base.cmd_v2.intr_disable = intr_disable;
 	cmd_base.cmd_v2.period = 0;

-- 
2.56.1

