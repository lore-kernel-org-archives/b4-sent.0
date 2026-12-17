From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Thu, 17 Dec 2026 11:47:34 -0600
Subject: [PATCH RFC ath-next v2 1/3] dt-bindings: net: wireless: ath12k:
 allow ieee80211-freq-limit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-ath12k-of-freq-limit-v2-1-8aedc1cd6c90@gmail.com>
References: <20261217-b4-ath12k-of-freq-limit-v2-0-8aedc1cd6c90@gmail.com>
In-Reply-To: <20261217-b4-ath12k-of-freq-limit-v2-0-8aedc1cd6c90@gmail.com>
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Johannes Berg <johannes@sipsolutions.net>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Baochen Qiang <baochen.qiang@oss.qualcomm.com>, 
 Vasanthakumar Thiagarajan <vasanthakumar.thiagarajan@oss.qualcomm.com>, 
 linux-wireless@vger.kernel.org, ath12k@lists.infradead.org, 
 devicetree@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797529653; l=4036;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=J+Vs45lpdC3OaegIlB8EyF284N9apCE9C8M0gJ8PYMg=;
 b=hFi3rcnbW5Vq+v8CK9WHvXjQeQxxaCilLbu3slQbIioWUjeaq8s882rehrBqTuDsEerc80PYv
 HXmTVNAUMKACiZYyLQDk9JFaqvRBew+uPFY87SMU2EdV+ZhDjUjdYXw
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The ath12k bindings do not reference ieee80211.yaml, so the wifi node
of an ath12k device cannot carry the common ieee80211-freq-limit
property. The bindings of ath9k, ath10k, ath11k and mt76 allow it.

The property is needed where the firmware and the board data of a
device announce more spectrum than its front end serves. The case at
hand is an IPQ5332 access point with two QCN9274 cards. One of them is
wired for 2.4 GHz only, and its board data announces 2.4, 5 and 6 GHz.

Reference ieee80211.yaml and allow the property in the four ath12k
bindings, after the resources of each node. A later patch makes the
driver read it.

Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 Documentation/devicetree/bindings/net/wireless/qcom,ath12k-wsi.yaml  | 5 +++++
 Documentation/devicetree/bindings/net/wireless/qcom,ath12k.yaml      | 5 +++++
 .../devicetree/bindings/net/wireless/qcom,ipq5332-wifi.yaml          | 5 +++++
 Documentation/devicetree/bindings/net/wireless/qcom,qcn6432.yaml     | 5 +++++
 4 files changed, 20 insertions(+)

diff --git a/Documentation/devicetree/bindings/net/wireless/qcom,ath12k-wsi.yaml b/Documentation/devicetree/bindings/net/wireless/qcom,ath12k-wsi.yaml
index fa64c8aa56f51..bf4d05ab09fbd 100644
--- a/Documentation/devicetree/bindings/net/wireless/qcom,ath12k-wsi.yaml
+++ b/Documentation/devicetree/bindings/net/wireless/qcom,ath12k-wsi.yaml
@@ -52,6 +52,8 @@ properties:
   reg:
     maxItems: 1
 
+  ieee80211-freq-limit: true
+
   qcom,calibration-variant:
     $ref: /schemas/types.yaml#/definitions/string
     description:
@@ -84,6 +86,9 @@ required:
   - compatible
   - reg
 
+allOf:
+  - $ref: ieee80211.yaml#
+
 additionalProperties: false
 
 examples:
diff --git a/Documentation/devicetree/bindings/net/wireless/qcom,ath12k.yaml b/Documentation/devicetree/bindings/net/wireless/qcom,ath12k.yaml
index cf3e1fd99c12d..47e9308966857 100644
--- a/Documentation/devicetree/bindings/net/wireless/qcom,ath12k.yaml
+++ b/Documentation/devicetree/bindings/net/wireless/qcom,ath12k.yaml
@@ -27,6 +27,8 @@ properties:
       If present, a board or platform specific string used to lookup
       usecase-specific firmware files for the device.
 
+  ieee80211-freq-limit: true
+
   vddaon-supply:
     description: VDD_AON supply regulator handle
 
@@ -73,6 +75,9 @@ required:
   - vddpcie0p9-supply
   - vddpcie1p8-supply
 
+allOf:
+  - $ref: ieee80211.yaml#
+
 additionalProperties: false
 
 examples:
diff --git a/Documentation/devicetree/bindings/net/wireless/qcom,ipq5332-wifi.yaml b/Documentation/devicetree/bindings/net/wireless/qcom,ipq5332-wifi.yaml
index 18cd91e2728cf..570b882f268c9 100644
--- a/Documentation/devicetree/bindings/net/wireless/qcom,ipq5332-wifi.yaml
+++ b/Documentation/devicetree/bindings/net/wireless/qcom,ipq5332-wifi.yaml
@@ -150,6 +150,8 @@ properties:
       - const: q6-caldb
       - const: mlo-global-mem
 
+  ieee80211-freq-limit: true
+
   qcom,calibration-variant:
     $ref: /schemas/types.yaml#/definitions/string
     description:
@@ -210,6 +212,9 @@ required:
   - qcom,smem-states
   - qcom,smem-state-names
 
+allOf:
+  - $ref: ieee80211.yaml#
+
 additionalProperties: false
 
 examples:
diff --git a/Documentation/devicetree/bindings/net/wireless/qcom,qcn6432.yaml b/Documentation/devicetree/bindings/net/wireless/qcom,qcn6432.yaml
index 96e1646205740..43703a4bc48a0 100644
--- a/Documentation/devicetree/bindings/net/wireless/qcom,qcn6432.yaml
+++ b/Documentation/devicetree/bindings/net/wireless/qcom,qcn6432.yaml
@@ -56,6 +56,8 @@ properties:
     description: Phandle to the MSI controller.
     maxItems: 1
 
+  ieee80211-freq-limit: true
+
   qcom,calibration-variant:
     $ref: /schemas/types.yaml#/definitions/string
     description:
@@ -115,6 +117,9 @@ required:
   - qcom,smem-states
   - qcom,smem-state-names
 
+allOf:
+  - $ref: ieee80211.yaml#
+
 additionalProperties: false
 
 examples:

-- 
2.43.0

