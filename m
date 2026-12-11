From: Joseph Telaak <joseph@telaak.dev>
Subject: [PATCH 0/2] usb: dwc2: Fix system suspend on the Siflower
 SF19A2890
Date: Fri, 11 Dec 2026 02:03:12 -0500
Message-Id: <20261211-dwc2-suspend-irq-v1-0-f1ef86da4a7d@telaak.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIADCgG2sC/yXMTQ6CMBBA4auQWTsJnRisXsW4KO1UhkXFDj8mh
 LtTZPkt3ltBOQsrPKoVMs+i8kkF5lKB71x6M0ooBqqpMVRfMSyeUCcdOAWU/EVvLMVoLbn7DUo
 2ZI7y+y+fr9M6tT378fjAtu007os+dAAAAA==
X-Change-ID: 20261204-dwc2-suspend-irq-c182ff882a97
To: Thinh Nguyen <Thinh.Nguyen@synopsys.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: Chuanhong Guo <gch981213@gmail.com>, linux-usb@vger.kernel.org, 
 linux-mips@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Joseph Telaak <joseph@telaak.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796972595; l=1686;
 i=joseph@telaak.dev; s=20261104; h=from:subject:message-id;
 bh=Z5EoBp77hNqbAMY+RtFQcNXbC1PM9maC4I0O2MUJ3VM=;
 b=YFwS7hGhArc9sxIkMEejJEHn2WbDr84U3oQIRfY4HgJYSLOqfqKobks/bcYxo+hoU7sk3+mS8
 MbdfVcbEYsYCeFBEYsylwe/VkDnmJgDpT4HKXRdLY/oYsXNJes7b9cd
X-Developer-Key: i=joseph@telaak.dev; a=ed25519;
 pk=oQI+UfddlZ0wK2ac4WKOGNjUl1ZEN8j9ZVFSqEDoNP0=
X-Endpoint-Received: by B4 Relay for joseph@telaak.dev/20261104 with auth_id=1404
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

System suspend hangs the Siflower SF19A2890, whose dwc2 support is in
usb-next.

With a device attached, dwc2_suspend() reads the core after the root
hub suspend has put it in partial power-down, and the SoC hangs on the
first read. Patch 1 turns partial power-down and clock gating off for
the SF19A2890. After that the device was lost on every resume, because
powering the PHY off resets it. Patch 2 keeps the PHY on in host-mode
suspend through a new parameter. Leaving the PHY out of reset in the
PHY driver instead breaks dwc2 unbind and bind, as the core soft reset
in probe then times out.

The PHY driver is on the list, reviewed:
https://patch.msgid.link/20261116-sf19a2890-usb-phy-v2-0-df3ce9d23f5a@telaak.dev
The device tree nodes for the controller and the PHY are not posted
yet.

Tested on a GL.iNet GL-SFT1200 with these two patches on usb-next and
pm_test=devices. With a USB stick attached, four suspends in a row all
resumed, and the stick read back the same after each one, after two
unbinds and binds of dwc2, and after one more suspend. With nothing
attached, five suspends, two unbinds and binds and one more suspend were
clean too.

---
Joseph Telaak (2):
      usb: dwc2: Disable power saving on the SF19A2890
      usb: dwc2: Keep the PHY on for host suspend on the SF19A2890

 drivers/usb/dwc2/core.h    | 7 +++++++
 drivers/usb/dwc2/debugfs.c | 1 +
 drivers/usb/dwc2/hcd.c     | 3 +++
 drivers/usb/dwc2/params.c  | 3 +++
 4 files changed, 14 insertions(+)
---
base-commit: d6ed2c3c5bb60dc173b2edf38044695b6aefedd2
change-id: 20261204-dwc2-suspend-irq-c182ff882a97

Best regards,
--  
Joseph Telaak <joseph@telaak.dev>

