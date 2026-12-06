From: Ricardo Pardini <ricardo@pardini.net>
Date: Sun, 06 Dec 2026 18:38:03 +0100
Subject: [PATCH 1/4] dt-bindings: vendor-prefixes: Add Mixtile
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-rk3588-mixtile-blade3-v1-1-49e5e73f3968@pardini.net>
References: <20261206-rk3588-mixtile-blade3-v1-0-49e5e73f3968@pardini.net>
In-Reply-To: <20261206-rk3588-mixtile-blade3-v1-0-49e5e73f3968@pardini.net>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Ricardo Pardini <ricardo@pardini.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=842; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=VWXAAacp1uJTYJEgr+79xSK0bA4tg3313vw/aMHmd5g=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrFZ2LE/nHlR/PlBBGwx6uj7DpmwrtLNER/+ZBy
 /3uBDIqAgCJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCaxWdiwAKCRA7Xj/jnsft
 6XtmB/0VsKfmOPpExO184rTHNNCwWmv5oGW24KwBkmv1y6HFfTXNFvnjR4dCejdFp4PaXwMbljs
 C8kpqH4F1x4uecAINDZSR8HX0gJnRlHPq8XicLMEEFJv/PkYFFXrrxK/ZxwLlvvAPAbH2LT11sf
 OJvqMp5r3hDmaQXIQz0ibIHTMYr/xyYfFr66oYiuKKXmIJcYlv2xF/TayMjPVV+j9y6CKgA4AoU
 bT6XniSVtElhWAAwxIb+6ouOMSwlmCz/uC28LRAetskWPwK4Pm4ZfsLtlLfKpwIHEMkkcQ1k7Tq
 pi8kiOVwFd48IYDu3aM5TAZLn96UIYXtda28flqZi8xADq6V
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Mixtile is a manufacturer of single board computers and edge devices
based on Rockchip SoCs.

Link: https://www.mixtile.com
Signed-off-by: Ricardo Pardini <ricardo@pardini.net>
---
 Documentation/devicetree/bindings/vendor-prefixes.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/vendor-prefixes.yaml b/Documentation/devicetree/bindings/vendor-prefixes.yaml
index 5471a06f93f1..e272342c0151 100644
--- a/Documentation/devicetree/bindings/vendor-prefixes.yaml
+++ b/Documentation/devicetree/bindings/vendor-prefixes.yaml
@@ -1126,6 +1126,8 @@ patternProperties:
     description: Mitsumi Electric Co., Ltd.
   "^mixel,.*":
     description: Mixel, Inc.
+  "^mixtile,.*":
+    description: Mixtile Limited
   "^miyoo,.*":
     description: Miyoo
   "^mntre,.*":

-- 
2.47.3

