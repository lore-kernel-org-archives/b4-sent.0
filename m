From: Devon Openheim <devopenm@proton.me>
Date: Thu, 24 Dec 2026 15:09:50 +0100
Subject: [PATCH] i2c: qup: skip qup_i2c_resume if device is runtime
 suspended
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-i2c-qup-resume-clk-leak-v1-1-2fe332e4c0fb@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CQAyF4auQrm2UQkjwKsZFZ6xQgUFbMCaEu
 wu6/F9evgVcTMXhnC1g8lbXMW2RHzKILadGUG9bA52oyolKDCUqRXzNTzTxeRCMfYe9cIcFcZ0
 XXElNBWzA0+Sunx9+uf7b5/CQOO3i/gjsgsE4xXafRtNG03Fgn8RgXb+zd2bdngAAAA==
X-Change-ID: 20261224-b4-i2c-qup-resume-clk-leak-32a913a6e923
To: Andi Shyti <andi.shyti@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-i2c@vger.kernel.org, 
 stable@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798121390; l=1398;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=Et5W6Lnfw5bDSWeJ/mE4G1VA71T9u+9OWsgjY5gDp3c=;
 b=ZAE+/enP4IR43Dgtb3e4AINWSqUMBA0pavE0Gn02MiB00nsG+hg0Ru8REe0Bpx0d9q/3aymLq
 Ju+kWlcwuYhBPnNTEWggG2MFmcCcQR8h3RwoYTtrLrXAcv6iW4zdoQR
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

qup_i2c_suspend() skips qup_i2c_pm_suspend_runtime() when the device is
already runtime suspended, whereas qup_i2c_resume() unconditionally calls
qup_i2c_pm_resume_runtime() (enabling core and iface clocks) followed by
pm_request_autosuspend() (a no-op on an already RPM_SUSPENDED device),
leaking +1 enable/prepare refcount per suspend/resume cycle and keeping
parent XO/bus clocks pinned on.

Skip qup_i2c_pm_resume_runtime() and pm_request_autosuspend() when
pm_runtime_suspended(device) is true so qup_i2c_resume() mirrors
qup_i2c_suspend().

Fixes: 331dcf421c34 ("i2c: qup: skip qup_i2c_suspend if the device is already runtime suspended")
Cc: stable@vger.kernel.org
Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/i2c/busses/i2c-qup.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/i2c/busses/i2c-qup.c b/drivers/i2c/busses/i2c-qup.c
index 731bce9f9..998a0580c 100644
--- a/drivers/i2c/busses/i2c-qup.c
+++ b/drivers/i2c/busses/i2c-qup.c
@@ -2000,6 +2000,9 @@ static int qup_i2c_resume(struct device *device)
 {
 	int ret;
 
+	if (pm_runtime_suspended(device))
+		return 0;
+
 	ret = qup_i2c_pm_resume_runtime(device);
 	if (ret)
 		return ret;

---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261224-b4-i2c-qup-resume-clk-leak-32a913a6e923

Best regards,
--  
Devon Openheim <devopenm@proton.me>

