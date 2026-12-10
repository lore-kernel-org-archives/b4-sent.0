From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Thu, 10 Dec 2026 19:52:07 +0800
Subject: [PATCH 2/2] i3c: mipi-i3c-hci: check the response data length in
 PIO mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-mipi-i3c-hci-pio-resp-v1-2-cd7b8e818b04@gmail.com>
References: <20261210-mipi-i3c-hci-pio-resp-v1-0-cd7b8e818b04@gmail.com>
In-Reply-To: <20261210-mipi-i3c-hci-pio-resp-v1-0-cd7b8e818b04@gmail.com>
To: Alexandre Belloni <alexandre.belloni@bootlin.com>
Cc: Frank Li <Frank.Li@nxp.com>, Adrian Hunter <adrian.hunter@intel.com>, 
 Maoyi Xie <maoyixie.tju@gmail.com>, linux-i3c@lists.infradead.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796903525; l=1696;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=XB4rH5VrtR9EwTbq9IZ7V0pMDBnsGww6HhbZH5gQ58A=;
 b=GmdY789/+7WowIG3xOqMGzZ/6ekPKAdmPYbDESNxSpG+XkXG9/EuDwBl+8cHwhQLZk/EJ0weW
 1ijaUdCLcOlA5O8zYXbira3pWQWnMweuNyf23K5FCEjpEfrE71Tq/uT
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

hci_pio_process_resp() takes the data length of a read from the
response descriptor. hci_pio_do_trailing_rx() then copies the bytes not
read yet from the RX FIFO to xfer->data. Nothing compares the length
with xfer->data_len. A longer length makes it write past the end of the
buffer.

Handle a read response longer than xfer->data_len like a bad TID.
hci_pio_err() then fails the pending transfers. It also resets the
response queue and the data FIFOs.

Found with a CodeQL-based static analysis tool and compile-tested only
with W=1.

Fixes: 9ad9a52cce28 ("i3c/master: introduce the mipi-i3c-hci driver")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/i3c/master/mipi-i3c-hci/pio.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/i3c/master/mipi-i3c-hci/pio.c b/drivers/i3c/master/mipi-i3c-hci/pio.c
index ddfee2c075e0..0b5a7388ad3d 100644
--- a/drivers/i3c/master/mipi-i3c-hci/pio.c
+++ b/drivers/i3c/master/mipi-i3c-hci/pio.c
@@ -567,6 +567,13 @@ static bool hci_pio_process_resp(struct i3c_hci *hci, struct hci_pio_data *pio)
 			hci_pio_err(hci, pio, STAT_PROG_ERRORS);
 			return false;
 		}
+		if (xfer->rnw && RESP_DATA_LENGTH(resp) > xfer->data_len) {
+			dev_err(&hci->master.dev,
+				"response data length too big (%lu > %u)\n",
+				RESP_DATA_LENGTH(resp), xfer->data_len);
+			hci_pio_err(hci, pio, STAT_PROG_ERRORS);
+			return false;
+		}
 		xfer->response = resp;
 
 		if (pio->curr_rx == xfer) {

-- 
2.34.1

