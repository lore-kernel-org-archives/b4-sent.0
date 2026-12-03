From: Igor Velkov <iav@iav.lv>
Subject: [PATCH 0/4] Fix the USB hub description on Kobol Helios64
Date: Thu, 03 Dec 2026 20:50:58 +0000
Message-Id: <20261203-h64-usb-fault-leds-v1-0-8d2ff6b6c742@iav.lv>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIADLWEWsC/x3MSwqAMAwA0atI1gba+kG9irioNtpAUWlUBPHuF
 pdvMfOAUGQS6LIHIl0svK0JOs9g8nZdCNklg1Gm1kYV6OsSTxlxtmc4MJATpMqN1BSubSsLKdw
 jzXz/03543w8J5I7uZAAAAA==
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Anand Moon <linux.amoon@gmail.com>
Cc: Dennis Gilmore <dgilmore@redhat.com>, devicetree@vger.kernel.org, 
 linux-usb@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1305; i=iav@iav.lv;
 h=from:subject:message-id; bh=AsYo/g3/4l8CHMmMXvPybZwgXT8oKTv3TKA7j6xgh4c=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNmC14yvTEvSkLgUfnDp0bhYCYFVWk05akG39rIYXxO/t
 rlw2p6nHaUsDGJcDLJiiiwTDmncylhy9a+/h/kDmDmsTCBDGLg4BWAi6/YxMlx0nSISZhO40vjf
 gQUJoQl3ulat8swS+Sgpp1GprrBpMgPDH94yoTrDCVvdwleXPI/P2Xj+QU9pRO+a/wHSS36sfOG
 cwAQA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Helios64 board file gives the USB 2.0 half of the VL815 hub the ID
of its SuperSpeed half, describes the RTL8156 adapter under the USB 2.0
half only, and describes the USB-A connectors as child nodes, which the
USB core has taken for hard-wired devices since v6.9.

Patches 1 and 2 extend the vl817 binding; patch 3 needs them only for
dtbs_check. VL815 gets no onboard_usb_dev entry: the board has no reset
GPIO and keeps the hub supply on. Patch 4 is independent.

Tested on Helios64 with v7.4-rc5: both hubs and the adapter get their
nodes, ports 1-3 of both hubs report hotplug, port 4 hard-wired, and the
fault LED blinks on panic.

---
Igor Velkov (4):
      dt-bindings: usb: vialab,vl817: Use usb-hub.yaml
      dt-bindings: usb: vialab,vl817: Add VL815
      arm64: dts: rockchip: Fix the USB hub description on Kobol Helios64
      arm64: dts: rockchip: Make the fault LED the panic indicator on Kobol Helios64

 .../devicetree/bindings/usb/vialab,vl817.yaml      |  25 ++-
 .../boot/dts/rockchip/rk3399-kobol-helios64.dts    | 172 +++++++++++++++++++--
 2 files changed, 179 insertions(+), 18 deletions(-)
---
base-commit: 3e016cc87fb9ff7b4174f9338cbd31314428c1a7
change-id: 20261203-h64-usb-fault-leds-e5dbe83d995a

Best regards,
-- 
Igor Velkov <iav@iav.lv>

