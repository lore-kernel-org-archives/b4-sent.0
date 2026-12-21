From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 08:10:43 +0000
Subject: [PATCH] serial: 8250_mtk: clear the DMA enable when the port runs
 without DMA
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-8250-mtk-dma-enable-v1-1-29fe5fa9d191@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/zWOyw7CIBBFf6Vh7USKqNhfMS54jIJaahg0NQ3/L
 mhcnpv7WhhhCkhs6BaW8BUoTLFCv+qY9TpeEIKrzAQXu170CowEJbYcxnwDN2rAqM0dQRi52XM
 lD9JZVsOPhOcwf4uPpx/T01zR5tbWHEYTgkk6Wt+khuuIc4b/VDP5QHlK73avlPIBpzN64q4AA
 AA=
X-Change-ID: 20261218-b4-8250-mtk-dma-enable-2b43708494dc
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-kernel@vger.kernel.org, linux-serial@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797840647; l=2381;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=tFAT6Bx0bilm/ydTBzyGALoQJPvBehNA0DFmHGewEVU=;
 b=ltho5kA1d+2VJzG2qV6+amuFuDbyoVPQuPLXISQNzbCNWA2J6RLyHMRRWyFTDlscT7tV1pr0X
 6kI0Hwx51ZjCRVrspetCZKpwclKOnx50joGU0Mg30kKTmuLCtyBEYiV
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

MTK_UART_DMA_EN is only written when the driver sets the port up for DMA.
A port that is used without DMA keeps the value a previous owner left
there. If that value enables RX DMA, the UART raises no RX data or RX
timeout interrupt, and received bytes stay in the FIFO.

Clear the register at startup when the port has no DMA.

Seen on an Amazon Fire HD 7 (2014, MT8135) after a kexec from the vendor
3.10 kernel, which uses DMA on the UART of the Wi-Fi and Bluetooth chip:
the first command to the chip timed out while its answer was waiting in
the FIFO. With this patch the driver receives the answer.

Prepared with help from an AI coding assistant.

Fixes: 85b5c1dd0456 ("serial: 8250-mtk: add uart DMA support")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
Tested on an Amazon Fire HD 7 (2014, MT8135) running next-20261218 with
further MT8135 patches that are not posted yet. The kernel was started by
kexec from the vendor 3.10 kernel; a cold boot was not tested.
---
 drivers/tty/serial/8250/8250_mtk.c | 10 +++++++++-
 1 file changed, 9 insertions(+), 1 deletion(-)

diff --git a/drivers/tty/serial/8250/8250_mtk.c b/drivers/tty/serial/8250/8250_mtk.c
index 3b6444f42221..91ba04bba437 100644
--- a/drivers/tty/serial/8250/8250_mtk.c
+++ b/drivers/tty/serial/8250/8250_mtk.c
@@ -191,8 +191,8 @@ static void mtk8250_dma_enable(struct uart_8250_port *up)
 
 static int mtk8250_startup(struct uart_port *port)
 {
-#ifdef CONFIG_SERIAL_8250_DMA
 	struct uart_8250_port *up = up_to_u8250p(port);
+#ifdef CONFIG_SERIAL_8250_DMA
 	struct mtk8250_data *data = port->private_data;
 
 	/* disable DMA for console */
@@ -204,6 +204,14 @@ static int mtk8250_startup(struct uart_port *port)
 		kfifo_reset(&port->state->port.xmit_fifo);
 	}
 #endif
+	/*
+	 * A previous owner (bootloader, or the kernel before a kexec) may have
+	 * left the port in DMA mode. Without DMA here the RX data and timeout
+	 * interrupts are then never raised: received bytes only make DMA
+	 * requests, and sit in the FIFO.
+	 */
+	if (!up->dma)
+		serial_out(up, MTK_UART_DMA_EN, 0);
 	memset(&port->icount, 0, sizeof(port->icount));
 
 	return serial8250_do_startup(port);

---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261218-b4-8250-mtk-dma-enable-2b43708494dc

Best regards,
--  
Erik Peterson <emcp@enser.io>

