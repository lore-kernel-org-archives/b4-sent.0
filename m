From: Joseph Telaak <joseph@telaak.dev>
Date: Fri, 11 Dec 2026 02:03:13 -0500
Subject: [PATCH 1/2] usb: dwc2: Disable power saving on the SF19A2890
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-dwc2-suspend-irq-v1-1-f1ef86da4a7d@telaak.dev>
References: <20261211-dwc2-suspend-irq-v1-0-f1ef86da4a7d@telaak.dev>
In-Reply-To: <20261211-dwc2-suspend-irq-v1-0-f1ef86da4a7d@telaak.dev>
To: Thinh Nguyen <Thinh.Nguyen@synopsys.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: Chuanhong Guo <gch981213@gmail.com>, linux-usb@vger.kernel.org, 
 linux-mips@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Joseph Telaak <joseph@telaak.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796972595; l=1761;
 i=joseph@telaak.dev; s=20261104; h=from:subject:message-id;
 bh=FDCe2CEy058cvw3fVzjRHV1gxbeaId4tSg7SQtKe3cw=;
 b=85zotmSOiaDUIbDUGnPHBTItYJqg22NCPaR35nnIO8mx/W7MKv1a/NdejKprqqG0a2pm8NExe
 zpPV9Tv7jeOBBoe5oYP2HbFzEwLK2u6Ke+iNbo/CnHNgt4XObo02WT4
X-Developer-Key: i=joseph@telaak.dev; a=ed25519;
 pk=oQI+UfddlZ0wK2ac4WKOGNjUl1ZEN8j9ZVFSqEDoNP0=
X-Endpoint-Received: by B4 Relay for joseph@telaak.dev/20261104 with auth_id=1404
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SF19A2890's dwc2 reports itself power optimized, so it defaults to
partial power-down. When the system suspends with a device attached,
the root hub suspend enters partial power-down, and dwc2_suspend() then
reads core registers with the core still in it. On the SF19A2890 the
first of those reads never completes and the SoC hangs.

Reading the core in partial power-down is a dwc2_suspend() problem of
its own, which goes unnoticed on cores where the read returns. Nothing
else uses partial power-down on the SF19A2890, and it has not been seen
to work there, so turn it off. Clock gating, the fallback when
power_down is none, gates the core's AHB clock (PCGCTL GATEHCLK) and
hangs the same read. Turn both off, as Rockchip, s3c6400 and socfpga
agilex do. The port then stays as it is until dwc2_suspend() powers the
PHY off.

On a GL.iNet GL-SFT1200 with a USB stick attached, the system hung on
the first suspend without this patch. With it, four suspends in a row
all resumed.

Fixes: 53150bee132c ("usb: dwc2: Add Siflower SF19A2890 support")
Signed-off-by: Joseph Telaak <joseph@telaak.dev>
---
 drivers/usb/dwc2/params.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/usb/dwc2/params.c b/drivers/usb/dwc2/params.c
index 1668537a31b4..5d66b5d701eb 100644
--- a/drivers/usb/dwc2/params.c
+++ b/drivers/usb/dwc2/params.c
@@ -245,6 +245,8 @@ static void dwc2_set_sf19a2890_params(struct dwc2_hsotg *hsotg)
 	p->max_transfer_size = 65535;
 	p->ahbcfg = GAHBCFG_HBSTLEN_INCR4 << GAHBCFG_HBSTLEN_SHIFT;
 	p->otg_int_unflagged = true;
+	p->power_down = DWC2_POWER_DOWN_PARAM_NONE;
+	p->no_clock_gating = true;
 }
 
 static void dwc2_set_stm32f4x9_fsotg_params(struct dwc2_hsotg *hsotg)

-- 
Git-155)

