From: Igor Velkov <iav@iav.lv>
Subject: [PATCH v2 0/4] Fix the USB hub description on Kobol Helios64
Date: Tue, 15 Dec 2026 19:21:58 +0000
Message-Id: <20261215-h64-usb-fault-leds-v2-0-2ec9f8eb7b14@iav.lv>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NQQ6CMBBFr0Jm7ZhSoIIr72FYtHQqkxAgLTQa0
 rtbOYDL95L//gGBPFOAe3GAp8iBlzmDvBQwjHp+EbLNDFJIVUpR4ahq3INBp/dpw4lsQGqsoba
 yXddoyMPVk+P3GX32mUcO2+I/50csf/ZvLpYosLXSOWXUcKvlg3W8ThH6lNIXy2BAB7EAAAA=
X-Change-ID: 20261203-h64-usb-fault-leds-e5dbe83d995a
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Anand Moon <linux.amoon@gmail.com>
Cc: Dennis Gilmore <dgilmore@redhat.com>, devicetree@vger.kernel.org, 
 linux-usb@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Icenowy Zheng <uwu@icenowy.me>, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1954; i=iav@iav.lv;
 h=from:subject:message-id; bh=QW2IoFKyhCSo0l9fLV5nRkyyRobnr+Bqc+VIhhGdz9I=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNmKk6Nq39g8e6/ibfqw/uPlXL7lFxtKZz7xSuHRqLpmk
 N7HJvWlo5SFQYyLQVZMkWXCIY1bGUuu/vX3MH8AM4eVCWQIAxenAExEYg3DP7OevE9Xbl+1X7vG
 9rxMotJ05Yfe9+8zrfmXsnxf8YOmo9mMDJNtns98X/qGv9DXYpkvv8UGvahFj9rSLRxFPqq/vbu
 WlQcA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Helios64 board file gives the USB 2.0 half of the VL815 hub the ID
of its SuperSpeed half, describes the RTL8156 adapter under the USB 2.0
half only, and describes the USB-A connectors as child nodes, which the
USB core has taken for hard-wired devices since v6.9.

Patch 1 adds VL815 to the vl817 binding, patch 2 limits the port numbers
of VL815 and VL817 to four. Patches 1 and 2 are for the USB tree, 3 and
4 for Rockchip. Patch 3 needs patch 1 and a632f93f0fc9 ("dt-bindings:
usb: vialab,vl817: derive subnodes from usb-hub.yaml") for dtbs_check
only, so the series is based on next-20261215. VL815 gets no
onboard_usb_dev entry: the board has no reset GPIO and keeps the hub
supply on. Patch 4 is independent.

Tested on Helios64 with v7.4-rc5: both hubs and the adapter get their
nodes, ports 1-3 of both hubs report hotplug, port 4 hard-wired, and the
fault LED blinks on panic.

---
Changes in v2:
- Drop "Use usb-hub.yaml": a632f93f0fc9 already switches the binding
  to usb-hub.yaml. Keep its port number limit as the new patch 2 and
  drop its peer-hub cleanup.
- Rebase onto next-20261215.
- Collect Rob's Acked-by on the VL815 patch (was 2/4, now 1/4).
- Link to v1: https://lore.kernel.org/r/20261203-h64-usb-fault-leds-v1-0-8d2ff6b6c742@iav.lv

---
Igor Velkov (4):
      dt-bindings: usb: vialab,vl817: Add VL815
      dt-bindings: usb: vialab,vl817: Limit the port numbers to four
      arm64: dts: rockchip: Fix the USB hub description on Kobol Helios64
      arm64: dts: rockchip: Make the fault LED the panic indicator on Kobol Helios64

 .../devicetree/bindings/usb/vialab,vl817.yaml      |  16 +-
 .../boot/dts/rockchip/rk3399-kobol-helios64.dts    | 172 +++++++++++++++++++--
 2 files changed, 176 insertions(+), 12 deletions(-)
---
base-commit: 25e3826fd0e2526f64bf8b664a2da5ea970c2ef0
change-id: 20261203-h64-usb-fault-leds-e5dbe83d995a

Best regards,
-- 
Igor Velkov <iav@iav.lv>

