From: Igor Velkov <iav@iav.lv>
Date: Tue, 15 Dec 2026 19:21:59 +0000
Subject: [PATCH v2 1/4] dt-bindings: usb: vialab,vl817: Add VL815
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-h64-usb-fault-leds-v2-1-2ec9f8eb7b14@iav.lv>
References: <20261215-h64-usb-fault-leds-v2-0-2ec9f8eb7b14@iav.lv>
In-Reply-To: <20261215-h64-usb-fault-leds-v2-0-2ec9f8eb7b14@iav.lv>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1171; i=iav@iav.lv;
 h=from:subject:message-id; bh=DCwctANWX4XRdd9/5SQgPtIcFRwfL2NaAnbdSxSIN+Q=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNmKk6OqFNp6T60KU+MKmy+UZbnFiPG2pKlcuMHB1sp81
 9KpP1U6SlkYxLgYZMUUWSYc0riVseTqX38P8wcwc1iZQIYwcHEKwETMzBkZ5toHVhja7nrw/tLt
 fFbTu3v2v3oR+3pJnrmd28OE/uC8k4wMvQF8NUr9vwwtWD0uqsb3K7lHLb/fdazzyx5D8+M/vps
 wAAA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

VL815 is a 4-port 5 Gbit/s USB hub, used on the Kobol Helios64. Like
VL817, it shows up as two hubs: a USB 2.0 hub with ID 2109:2815 and a
SuperSpeed hub with ID 2109:0815.

Acked-by: Rob Herring (Arm) <robh@kernel.org>
Signed-off-by: Igor Velkov <iav@iav.lv>
---
 Documentation/devicetree/bindings/usb/vialab,vl817.yaml | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/usb/vialab,vl817.yaml b/Documentation/devicetree/bindings/usb/vialab,vl817.yaml
index 1900444bec31..a0653b1d5566 100644
--- a/Documentation/devicetree/bindings/usb/vialab,vl817.yaml
+++ b/Documentation/devicetree/bindings/usb/vialab,vl817.yaml
@@ -4,7 +4,7 @@
 $id: http://devicetree.org/schemas/usb/vialab,vl817.yaml#
 $schema: http://devicetree.org/meta-schemas/core.yaml#
 
-title: Via labs VL817 USB 3.1 hub controller
+title: Via labs VL815 and VL817 USB hub controllers
 
 maintainers:
   - Anand Moon <linux.amoon@gmail.com>
@@ -15,7 +15,9 @@ allOf:
 properties:
   compatible:
     enum:
+      - usb2109,2815
       - usb2109,2817
+      - usb2109,815
       - usb2109,817
 
   reg: true

-- 
2.53.0

