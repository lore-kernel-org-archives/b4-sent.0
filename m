From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:26:17 +0400
Subject: [PATCH ath-next] wifi: ath11k: map the device BAR only once
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-lpr-ath-v1-1-f74354048f9a@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMywqDMBBFf0Xu2oEk9P0r4iKN0zoiacikRRD/v
 bFdHu49Z4VyFlbcmhWZP6LyihVs2yCMPj6ZZKgMZ9zJOmNJXaI5ZfJlJHMO4Xo4XjwPBtVImR+
 y/God9kPkpaD/L/q+TxzKHsO2fQHu5kkXeQAAAA==
X-Change-ID: 20261201-s2p-lpr-ath-07cc9458aed0
To: Kalle Valo <kvalo@kernel.org>
Cc: linux-wireless@vger.kernel.org, ath11k@lists.infradead.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153179; l=2040;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=ty2eYjGrL7qCG680rPkoW/7G/nWgvGpi9XdFzmGxFb0=;
 b=pupKb7miscUI2Le1l5IPLRqEY//VB1JqcImnvIprQgYntrwH82NnuKcdglZU5IuIC91iw0HJv
 eouEJzZ49DCDg8Ha+zbjMzx3IXp9hUEOnfpCjuVi0HNeiKx+D4bA5Z0
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On hybrid bus devices ath11k_qmi_request_device_info() maps the BAR
reported by the firmware with devm_ioremap() and stores it in ab->mem.
This runs every time the firmware QMI service arrives, so again after
each firmware crash and after ath11k_core_reset(). Every recovery adds
a 2 MiB mapping and the previous one stays until the driver is
unbound.

Keep the first mapping and skip devm_ioremap() when ab->mem is already
set. The request is still sent and the response is still checked.

Fixes: 676f8905fff9 ("ath11k: Fetch device information via QMI for WCN6750")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Each firmware recovery on WCN6750 maps the device BAR again with
devm_ioremap(), and the old 2 MiB mapping stays until unbind.

I found this with spec2patch. I model-checked the probe and remove paths
of the driver with CBMC against formal specifications of the kernel APIs
it calls. The specifications are checked against the kernel source, and
some of them are proved in Rocq against a transcription of the kernel
code. I also checked lock usage separately. With the help of an AI
coding assistant (Claude); I reviewed the analysis and the fix.
Compile-tested only, not tested on hardware.
---
 drivers/net/wireless/ath/ath11k/qmi.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/net/wireless/ath/ath11k/qmi.c b/drivers/net/wireless/ath/ath11k/qmi.c
index 7dc07339b957..d82730b08e78 100644
--- a/drivers/net/wireless/ath/ath11k/qmi.c
+++ b/drivers/net/wireless/ath/ath11k/qmi.c
@@ -2174,6 +2174,10 @@ static int ath11k_qmi_request_device_info(struct ath11k_base *ab)
 		goto out;
 	}
 
+	/* the mapping is kept across firmware restarts */
+	if (ab->mem)
+		return 0;
+
 	bar_addr_va = devm_ioremap(ab->dev, resp.bar_addr, resp.bar_size);
 
 	if (!bar_addr_va) {

---
base-commit: 92adc530e9b0c1f680a3b78326e069b55ccf2029
change-id: 20261201-s2p-lpr-ath-07cc9458aed0

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

