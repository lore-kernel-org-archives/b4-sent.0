From: =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Date: Fri, 11 Dec 2026 02:51:12 +0100
Subject: [PATCH RFC 1/7] dt-bindings: net: wwan: add Qualcomm SDX55M
 flashless modem
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261211-work-sdx55m-rfc-b4-v1-1-760486466777@dawidwrobel.com>
References: <20261211-work-sdx55m-rfc-b4-v1-0-760486466777@dawidwrobel.com>
In-Reply-To: <20261211-work-sdx55m-rfc-b4-v1-0-760486466777@dawidwrobel.com>
To: Manivannan Sadhasivam <mani@kernel.org>, 
 Jeff Hugo <jeff.hugo@oss.qualcomm.com>, Bjorn Helgaas <bhelgaas@google.com>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Abel Vesa <abelvesa@kernel.org>, 
 =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Cc: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Krishna Chaitanya Chundru <krishna.chundru@oss.qualcomm.com>, 
 Kishore Batta <kishore.batta@oss.qualcomm.com>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Johan Hovold <johan@kernel.org>, 
 Chris Lew <christopher.lew@oss.qualcomm.com>, 
 Daniel J Blueman <daniel@quora.org>, 
 Sergey Ryazanov <ryazanov.s.a@gmail.com>, 
 Johannes Berg <johannes@sipsolutions.net>, mhi@lists.linux.dev, 
 linux-arm-msm@vger.kernel.org, linux-pci@vger.kernel.org, 
 linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2065; i=me@dawidwrobel.com;
 h=from:subject:message-id; bh=kIJCkODyQJ/Xqp22G1Bn0a4xijj1OPYXhoq0+l+J81k=;
 b=owGbwMvMwCV2qrTGfeXVd28ZT6slMWRLh4veK04yOmLdtnDlWraDm13mxcv+0u8qv7dm96rTc
 U9zjWP3dZSyMIhxMciKKbLopQXtsQp++f3di9/hMHNYmUCGMHBxCsBEpgUz/C/dbbq1yejmgsdX
 fafKsc/V1uK94Tu5n/3upd6u15Yv7A8xMvx0lylgFnJdts3O/uf6uwf0MzOehFY23Vy0ZeqiU7O
 qLrEBAA==
X-Developer-Key: i=me@dawidwrobel.com; a=openpgp;
 fpr=B64A778E0E64049A70C831C8B7B81FA12B282A92
X-Endpoint-Received: by B4 Relay for me@dawidwrobel.com/default with auth_id=901
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The PCI IDs of an SDX55M modem do not tell whether it has flash of its
own, so they cannot select how the host must drive it.

Document the PCIe endpoint node, with a "qcom,flashless" property for a
modem without flash.

Signed-off-by: Dawid Wróbel <me@dawidwrobel.com>
---
 .../devicetree/bindings/net/wwan/qcom,sdx55m.yaml  | 56 ++++++++++++++++++++++
 1 file changed, 56 insertions(+)

diff --git a/Documentation/devicetree/bindings/net/wwan/qcom,sdx55m.yaml b/Documentation/devicetree/bindings/net/wwan/qcom,sdx55m.yaml
new file mode 100644
index 000000000000..baf0b7342260
--- /dev/null
+++ b/Documentation/devicetree/bindings/net/wwan/qcom,sdx55m.yaml
@@ -0,0 +1,56 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/net/wwan/qcom,sdx55m.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Qualcomm SDX55M modem (PCIe)
+
+maintainers:
+  - Dawid Wróbel <me@dawidwrobel.com>
+
+description:
+  SDX55M modem attached over PCIe. Its PCI IDs do not tell whether it has
+  flash of its own, so the qcom,flashless property marks a modem without
+  flash.
+
+properties:
+  compatible:
+    const: pci17cb,0306
+
+  reg:
+    maxItems: 1
+
+  qcom,flashless:
+    type: boolean
+    description:
+      The modem has no flash attached. The host loads its images over MHI
+      and the Sahara protocol and serves its EFS.
+
+required:
+  - compatible
+  - reg
+
+additionalProperties: false
+
+examples:
+  - |
+    pcie {
+        #address-cells = <3>;
+        #size-cells = <2>;
+
+        pcie@0 {
+            device_type = "pci";
+            reg = <0x0 0x0 0x0 0x0 0x0>;
+            #address-cells = <3>;
+            #size-cells = <2>;
+            ranges;
+            bus-range = <0x01 0xff>;
+
+            wwan@0 {
+                compatible = "pci17cb,0306";
+                reg = <0x10000 0x0 0x0 0x0 0x0>;
+                qcom,flashless;
+            };
+        };
+    };

-- 
2.56.1

