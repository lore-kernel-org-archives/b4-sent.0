Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
From: Mizuno Miotsuki <founder@crepuse.com>
To: dmitry.torokhov@gmail.com
Cc: krzk+dt@kernel.org, linux-input@vger.kernel.org, 
 linux-kernel@vger.kernel.org, icenowy@aosc.io, conor+dt@kernel.org, 
 robh@kernel.org, devicetree@vger.kernel.org
Subject: [PATCH v5 RESEND 1/3] dt-bindings: vendor-prefixes: add Nsiway
Date: Wed, 02 Dec 2026 21:45:21 GMT
Message-ID: <179624792144.94024.17930611568450859724.ns2009-v5-resend-1@crepuse.com>
In-Reply-To: <179624792144.94024.11185562601429753102.ns2009-v5-resend-0@crepuse.com>
References: <179624792144.94024.11185562601429753102.ns2009-v5-resend-0@crepuse.com>
X-Mailer: b4 0.16.0
MIME-Version: 1.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=918; i=founder@crepuse.com;
 s=20261012; h=from:subject:message-id;
 bh=WXZF/+u+SPxCj0mvhT/nD0fF7Smil0RflWNMJKJzf6A=;
 b=owGbwMvMwCUmds2G2fVJ/hLG02pJDNkCkwUVNoVufHSLmdd0yw/fdQJL09zPi1s/ztntpF370
 95D+8WWjoksDGJcDJZiiiyzRdnLDzWvuDZ3QpMdzBxWJpAh0iINDEDAwsCXm5hXaqRjpGeqbahn
 aKRjoGPMwMUpAFOd5cXwm7VvqWX6rqW3v016e2O5+aPpXLsO83A8ml89J23F7T0reqwYGZa0smn
 xL/E0+CORzKz+8dsWYWbvEq7PEkWLfa8uW6V7kRcA
X-Developer-Key: i=founder@crepuse.com; a=openpgp;
 fpr=9B150777C283A8D69D90823E16D63C0345E46FA4
X-Endpoint-Received: by B4 Relay for founder@crepuse.com/20261012 with auth_id=1166
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Mizuno Miotsuki <founder@crepuse.com>

Nsiway manufactures the NS2009 I2C resistive touchscreen controller.
Add its vendor prefix for the touchscreen binding.

Signed-off-by: Mizuno Miotsuki <founder@crepuse.com>
Acked-by: Conor Dooley <conor.dooley@microchip.com>
---
 Documentation/devicetree/bindings/vendor-prefixes.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/vendor-prefixes.yaml b/Documentation/devicetree/bindings/vendor-prefixes.yaml
index ba2002969373..a180012054c9 100644
--- a/Documentation/devicetree/bindings/vendor-prefixes.yaml
+++ b/Documentation/devicetree/bindings/vendor-prefixes.yaml
@@ -1214,6 +1214,8 @@ patternProperties:
     description: Novatek
   "^novtech,.*":
     description: NovTech, Inc.
+  "^nsiway,.*":
+    description: Shenzhen Nsiway Technology Co., Ltd.
   "^nuclei,.*":
     description: Nuclei System Technology
   "^numonyx,.*":

-- 
2.56.0




