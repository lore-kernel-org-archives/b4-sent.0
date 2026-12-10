From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Thu, 10 Dec 2026 19:52:06 +0800
Subject: [PATCH 1/2] i3c: mipi-i3c-hci: stop the PIO command loop after an
 error
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-mipi-i3c-hci-pio-resp-v1-1-cd7b8e818b04@gmail.com>
References: <20261210-mipi-i3c-hci-pio-resp-v1-0-cd7b8e818b04@gmail.com>
In-Reply-To: <20261210-mipi-i3c-hci-pio-resp-v1-0-cd7b8e818b04@gmail.com>
To: Alexandre Belloni <alexandre.belloni@bootlin.com>
Cc: Frank Li <Frank.Li@nxp.com>, Adrian Hunter <adrian.hunter@intel.com>, 
 Maoyi Xie <maoyixie.tju@gmail.com>, linux-i3c@lists.infradead.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796903525; l=1620;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=imWmzQbclnZ0KlTZHtTi/xjOw2O1MPBuuTmtZ02Pie4=;
 b=kaiC6k/3UOJfw+DrJ5OXj2nDZI+iMvQXRvXWuF+K1z8JXiEvBK+HBQ2ZU5eVgOPUxQwd3jhkP
 IgJB2K+WHt4CJME5qKODPVPaueXWvdgKYcKBtuzkvoTw9OOomNvg+K+
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

hci_pio_queue_resp() runs hci_pio_process_resp() when no response is
pending. The response queue can still hold a response that no transfer
waits for. One example is the late response of a transfer that timed
out. Its TID does not match, so hci_pio_process_resp() calls
hci_pio_err(). hci_pio_err() fails all queued transfers and sets
pio->curr_xfer to NULL. hci_pio_process_cmd() then passes NULL to
hci_pio_write_cmd().

Leave the loop when pio->curr_xfer is NULL after hci_pio_queue_resp().

Noticed during an LLM-assisted code review and compile-tested only
with W=1.

Fixes: 9ad9a52cce28 ("i3c/master: introduce the mipi-i3c-hci driver")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/i3c/master/mipi-i3c-hci/pio.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/i3c/master/mipi-i3c-hci/pio.c b/drivers/i3c/master/mipi-i3c-hci/pio.c
index 439578a6eb54..ddfee2c075e0 100644
--- a/drivers/i3c/master/mipi-i3c-hci/pio.c
+++ b/drivers/i3c/master/mipi-i3c-hci/pio.c
@@ -651,6 +651,12 @@ static bool hci_pio_process_cmd(struct i3c_hci *hci, struct hci_pio_data *pio)
 		 * with results from previous commands.
 		 */
 		hci_pio_queue_resp(hci, pio);
+		/*
+		 * A rejected response makes hci_pio_err() fail
+		 * every queued transfer, this one included.
+		 */
+		if (!pio->curr_xfer)
+			break;
 		/*
 		 * Finally send the command.
 		 */

-- 
2.34.1

