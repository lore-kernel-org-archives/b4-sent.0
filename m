From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:47:33 +0000
Subject: [PATCH 3/3] bus: mhi: pci_generic: Validate CHDBOFF before writing
 EDL doorbell
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-bus-mhi-host-bounds-v1-3-d08d61eb9237@gmail.com>
References: <20261226-bus-mhi-host-bounds-v1-0-d08d61eb9237@gmail.com>
In-Reply-To: <20261226-bus-mhi-host-bounds-v1-0-d08d61eb9237@gmail.com>
To: mani@kernel.org
Cc: linux-kernel@vger.kernel.org, jeff.hugo@oss.qualcomm.com, 
 linux-arm-msm@vger.kernel.org, mhi@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285650; l=1977;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=HW44sfBiZZ1QvhPF9r/3gdX/JlbETzFh6DaFVuH//H8=;
 b=vkLSmnm/9jkO+djubTu6KfOS2ZqfWnPTsMsMQCHRsgN5nOaeFNudP3PMQVSsPWVoQD+FX7VrR
 oADjPqkssaqDnLL1sEpFxQVKqXbDN6hNXBVyWjEZFfZhtFcJnGCvNdm
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mhi_pci_generic_edl_trigger() is reachable from userspace via the
trigger_edl sysfs attribute on devices setting .edl_trigger = true. It
reads CHDBOFF via mhi_get_channel_doorbell_offset() (which performs no
bounds checking; mhi_pci_read_reg() unconditionally returns 0) and then
writes two 32-bit values at base + val + (8 * MHI_EDL_DB) (+4 and +0).

If the device is inaccessible (e.g. link-down, D3cold, Unsupported
Request returning 0xffffffff) or reports a bogus CHDBOFF, edl_db points
outside the mapped MMIO region and the writes fault or corrupt adjacent
mappings.

Validate that 8 * (MHI_EDL_DB + 1) bytes starting at val fit within
mhi_cntrl->reg_len using an overflow/underflow-safe check, returning
-ERANGE via the existing err_get_chdb cleanup path otherwise.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/bus/mhi/host/pci_generic.c | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/drivers/bus/mhi/host/pci_generic.c b/drivers/bus/mhi/host/pci_generic.c
index ca9ef4a..3f09315 100644
--- a/drivers/bus/mhi/host/pci_generic.c
+++ b/drivers/bus/mhi/host/pci_generic.c
@@ -1348,6 +1348,7 @@ static void health_check(struct timer_list *t)
 
 static int mhi_pci_generic_edl_trigger(struct mhi_controller *mhi_cntrl)
 {
+	const size_t db_size = 8UL * (MHI_EDL_DB + 1);
 	void __iomem *base = mhi_cntrl->regs;
 	void __iomem *edl_db;
 	int ret;
@@ -1366,6 +1367,15 @@ static int mhi_pci_generic_edl_trigger(struct mhi_controller *mhi_cntrl)
 	if (ret)
 		goto err_get_chdb;
 
+	if (db_size > mhi_cntrl->reg_len ||
+	    val > mhi_cntrl->reg_len - db_size) {
+		dev_err(mhi_cntrl->cntrl_dev,
+			"CHDB offset: 0x%x out of range (size: 0x%zx, reg_len: 0x%zx)\n",
+			val, db_size, mhi_cntrl->reg_len);
+		ret = -ERANGE;
+		goto err_get_chdb;
+	}
+
 	edl_db = base + val + (8 * MHI_EDL_DB);
 
 	mhi_cntrl->write_reg(mhi_cntrl, edl_db + 4, upper_32_bits(MHI_EDL_COOKIE));

-- 
2.98.0

