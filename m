From: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
Date: Wed, 16 Dec 2026 10:03:07 +0100
Subject: [PATCH net-next v7 2/4] net: qrtr: Assign unique node id for MHI
 endpoints
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-qrtr-multi-ep-v7-2-b7634376bfe6@oss.qualcomm.com>
References: <20261216-qrtr-multi-ep-v7-0-b7634376bfe6@oss.qualcomm.com>
In-Reply-To: <20261216-qrtr-multi-ep-v7-0-b7634376bfe6@oss.qualcomm.com>
To: Manivannan Sadhasivam <mani@kernel.org>, 
 "David S. Miller" <davem@davemloft.net>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Simon Horman <horms@kernel.org>, 
 Jeff Johnson <jjohnson@kernel.org>, Eric Dumazet <edumazet@kernel.org>, 
 Eric Dumazet <edumazet@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-wireless@vger.kernel.org, 
 ath11k@lists.infradead.org, ath12k@lists.infradead.org, 
 Bjorn Andersson <andersson@kernel.org>, 
 Chris Lew <christopher.lew@oss.qualcomm.com>, 
 Deepak Kumar Singh <deepak.singh@oss.qualcomm.com>, 
 Raj Kumar Bhagat <raj.bhagat@oss.qualcomm.com>, 
 Juha-Matti Tilli <juha-matti.tilli@iki.fi>, 
 Jeff Hugo <jeff.hugo@oss.qualcomm.com>, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3627;
 i=manivannan.sadhasivam@oss.qualcomm.com; h=from:subject:message-id;
 bh=XZ62ygbuqzqzmADeFDPfxNF67PPvAX0S0DWHQ0SMGLk=;
 b=owEBbQGS/pANAwAKAVWfEeb+kc71AcsmYgBrIlPN4VO0CSAAWfpcPyxboKP8wsWm8qvWJq4Fg
 H4nWar+ZjmJATMEAAEKAB0WIQRnpUMqgUjL2KRYJ5dVnxHm/pHO9QUCayJTzQAKCRBVnxHm/pHO
 9VQ4B/9cxJRh3bDCwshLQxz4oMWeml5ZrXJT+Rd3CobPwl0K2iMn6vwU6BqHdYmyPDFJzl2Pqc4
 ziv6ZzHNCCg9HnruXw5tfBFFZqdVc0TD3bPiQfSkl1YQ6RKMBA8BANKLnDg70+UodL3s8HhthmK
 Jg21IX9V8JEeYhrITvb/korVs+Ojpm0LhMS/b7aBKxMJAj33TaCitcFi+kOedCuDo9mL4hcgC4i
 0nqTV3nDZgkYu4+5DekEobM7MMSGG1n3aRDGHcfUmtLvkiGN0Gkk4SmbN1rpcxYGjzc3qYxRkq6
 kwh71BmMaB3yW0Hfyn1aWjoQD8tJJiE/DJ/zi6M1uDapbrWm
X-Developer-Key: i=manivannan.sadhasivam@oss.qualcomm.com; a=openpgp;
 fpr=C668AEC3C3188E4C611465E7488550E901166008
X-Endpoint-Received: by B4 Relay for manivannan.sadhasivam@oss.qualcomm.com/default with auth_id=461
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Now that the QRTR driver allows using the unique node id for each device,
which is different from the node id received from the remote node, compute
a unique node id using a new API, qrtr_host_node_id().

This API takes the 'index' parameter and adds it to QRTR_NODE_HOST_BASE.
The index comes from an allocator, so the host assigned ids are unique
among themselves. The base is chosen just above the 16-bit range a v2
header can express, so an endpoint using v2 can never advertise itself
with an id in the host range. That is the only guarantee. An endpoint
using v1 can advertise any 32-bit id for itself, and a bridged node id
travels in a control packet, which is 32-bit for both header versions. So
a collision is possible, but unlikely as the firmware assigned node ids
are either smaller than this base or in the range of 0x08e5ff85. Such a
collision is caught when the id is added to the node lookup table.

Finally, call the new API from MHI endpoint driver by passing the MHI
controller index as the parameter. The MHI controller index is unique for
each controller, thereby for each MHI endpoint device.

Signed-off-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
 MAINTAINERS        |  1 +
 include/net/qrtr.h | 29 +++++++++++++++++++++++++++++
 net/qrtr/mhi.c     |  4 +++-
 3 files changed, 33 insertions(+), 1 deletion(-)

diff --git a/MAINTAINERS b/MAINTAINERS
index 0cf311e6c4be..dfec5181c6e1 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -23139,6 +23139,7 @@ QUALCOMM IPC ROUTER (QRTR) DRIVER
 M:	Manivannan Sadhasivam <mani@kernel.org>
 L:	linux-arm-msm@vger.kernel.org
 S:	Maintained
+F:	include/net/qrtr.h
 F:	include/trace/events/qrtr.h
 F:	include/uapi/linux/qrtr.h
 F:	net/qrtr/
diff --git a/include/net/qrtr.h b/include/net/qrtr.h
new file mode 100644
index 000000000000..41e56e1d19f1
--- /dev/null
+++ b/include/net/qrtr.h
@@ -0,0 +1,29 @@
+/* SPDX-License-Identifier: GPL-2.0 */
+
+#ifndef _NET_QRTR_H
+#define _NET_QRTR_H
+
+#include <linux/types.h>
+
+/*
+ * Base for the node ids the host assigns to endpoints. It sits just above the
+ * 16-bit range a v2 header can express, so an endpoint using v2 can never
+ * advertise itself with an id in this range, but that is the only guarantee.
+ * An endpoint using v1 can advertise any 32-bit id for itself, and a bridged
+ * node id travels in a control packet, which is 32-bit for both header
+ * versions. So a collision is possible, but unlikely as the firmware assigned
+ * node ids are either smaller than this base or in the range of 0x08e5ff85.
+ * A collision is caught when the id is added to the node lookup table.
+ */
+#define QRTR_NODE_HOST_BASE 0x10000u
+
+/*
+ * Compute host node id from a per-device index. The index must be unique among
+ * the host assigned endpoints.
+ */
+static inline unsigned int qrtr_host_node_id(unsigned int index)
+{
+	return QRTR_NODE_HOST_BASE + index;
+}
+
+#endif /* _NET_QRTR_H */
diff --git a/net/qrtr/mhi.c b/net/qrtr/mhi.c
index 1040c3c8cfd6..e9377f818b4d 100644
--- a/net/qrtr/mhi.c
+++ b/net/qrtr/mhi.c
@@ -6,6 +6,7 @@
 #include <linux/mhi.h>
 #include <linux/module.h>
 #include <linux/skbuff.h>
+#include <net/qrtr.h>
 #include <net/sock.h>
 
 #include "qrtr.h"
@@ -127,7 +128,8 @@ static int qcom_mhi_qrtr_probe(struct mhi_device *mhi_dev,
 	if (rc)
 		return rc;
 
-	rc = qrtr_endpoint_register(&qdev->ep, QRTR_EP_NID_AUTO);
+	rc = qrtr_endpoint_register(&qdev->ep,
+				    qrtr_host_node_id(mhi_dev->mhi_cntrl->index));
 	if (rc)
 		goto err_unprepare;
 

-- 
2.43.0

