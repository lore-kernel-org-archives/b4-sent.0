From: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
Date: Fri, 04 Dec 2026 19:30:47 +0530
Subject: [PATCH 1/2] dt-bindings: PCI: Add generic PCI Endpoint Controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-pci-ep-generic-v1-1-30c0e44e170f@oss.qualcomm.com>
References: <20261204-pci-ep-generic-v1-0-30c0e44e170f@oss.qualcomm.com>
In-Reply-To: <20261204-pci-ep-generic-v1-0-30c0e44e170f@oss.qualcomm.com>
To: Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Rob Herring <robh@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-pci@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2011;
 i=manivannan.sadhasivam@oss.qualcomm.com; h=from:subject:message-id;
 bh=hAIVfYz70dq8WnjHVDWNlVtaYnif12zlL5UIY/617aQ=;
 b=owEBbQGS/pANAwAKAVWfEeb+kc71AcsmYgBrEsesdwLeKNLftsY+JBaQpKyp4EWWliVU+bqVR
 cH0/6TyVjyJATMEAAEKAB0WIQRnpUMqgUjL2KRYJ5dVnxHm/pHO9QUCaxLHrAAKCRBVnxHm/pHO
 9WLeB/0UoKePI4lyzthurfoguWVo8OZWZShjP05EM2dEhqsn1Nnp4jHOVkPMyb10KXEvdwdFj8+
 BLI9w29fHtVwrjY7DoHa7gKVbGM30JIuUoUsDfKPCMsscn9KPeXKvNmoyPX12P2KYb3du9oL/qX
 etTpq54kOKG5kEvr6tE3mji69rQoHp0tNaucLmuAVdaW7hHWFMF/n5T4IwlIa9AC8Uvfkbj2Vb6
 jJ4cB9Azyv1il7EMQ9sE6iyMf+3bvehUVH+NKYgIW6+BMMv2z1p9unGRQ5BDMRAFvddmR5sMr1e
 r6Lux9IWd2IHFLTYNv4RMbNKzGrm2ZQ/E0cnMjDzse5Jk00R
X-Developer-Key: i=manivannan.sadhasivam@oss.qualcomm.com; a=openpgp;
 fpr=C668AEC3C3188E4C611465E7488550E901166008
X-Endpoint-Received: by B4 Relay for manivannan.sadhasivam@oss.qualcomm.com/default with auth_id=461
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a devicetree binding for PCI Endpoint Controllers that are initialised
by firmware or provided by an emulation such as QEMU. These controllers
need no clock, regulator or PHY as all resources are supposed to be
initialised by the firmware. So the binding only describes the
memory-mapped 'ctrl' region used to configure the Functions and the
'outbound' region used to communicate with the Root Complex.

Signed-off-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
 .../devicetree/bindings/pci/pci-ep-generic.yaml    | 48 ++++++++++++++++++++++
 1 file changed, 48 insertions(+)

diff --git a/Documentation/devicetree/bindings/pci/pci-ep-generic.yaml b/Documentation/devicetree/bindings/pci/pci-ep-generic.yaml
new file mode 100644
index 000000000000..aa0ba619fe25
--- /dev/null
+++ b/Documentation/devicetree/bindings/pci/pci-ep-generic.yaml
@@ -0,0 +1,48 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/pci/pci-ep-generic.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Generic PCI Endpoint Controller
+
+maintainers:
+  - Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
+
+description:
+  A PCI Endpoint Controller that is initialised by firmware or provided by an
+  emulation, and is configured through a memory-mapped control region.
+
+properties:
+  compatible:
+    const: pci-ep-generic
+
+  reg:
+    items:
+      - description: control region
+      - description: outbound window
+
+  reg-names:
+    items:
+      - const: ctrl
+      - const: outbound
+
+required:
+  - compatible
+  - reg
+  - reg-names
+
+allOf:
+  - $ref: pci-ep.yaml#
+
+unevaluatedProperties: false
+
+examples:
+  - |
+    pcie-ep@10000000 {
+        compatible = "pci-ep-generic";
+        reg = <0x10000000 0x1000>,
+              <0x20000000 0x8000000>;
+        reg-names = "ctrl", "outbound";
+    };
+...

-- 
2.53.0

