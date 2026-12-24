From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:22:23 +0000
Subject: [PATCH v2 1/3] dt-bindings: input: syna,rmi4: Allow wakeup-source
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-rmi4-wakeup-v2-1-a8e05f66d2ff@enser.io>
References: <20261224-b4-rmi4-wakeup-v2-0-a8e05f66d2ff@enser.io>
In-Reply-To: <20261224-b4-rmi4-wakeup-v2-0-a8e05f66d2ff@enser.io>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, "Jason A. Donenfeld" <Jason@zx2c4.com>, 
 Matthias Schiffer <matthias.schiffer@ew.tq-group.com>, 
 Vincent Huang <vincent.huang@tw.synaptics.com>, 
 Abel Vesa <abelvesa@kernel.org>, Casey Connolly <casey.connolly@linaro.org>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Roman Vivchar <rva333@protonmail.com>, linux-input@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082543; l=1048;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=ZBX/2XWcgFPx21LDXV2oHGqtpeOIltHMBU+NqCN9XRY=;
 b=+l2LzUpir/Bs52+KYkpDbXuzSGUupc48+Z8JgEaQGLDnFNIq+ooWIqpjZLIIsju/6f8Q9q75q
 OrhkQDwUJ0HA57MCHqtp7n+O3OH2/r51h5Xdvjwx7cKZyB+JOMb6jG5
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An RMI4 touch controller can wake a sleeping system: while its supplies
stay on, the controller keeps sensing in its low-power mode and asserts
the attention interrupt when the screen is touched. Whether that wakes
the system depends on the board, which has to route the interrupt to a
wakeup-capable input and be able to keep the supplies on.

Allow the common wakeup-source property to describe such boards.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 Documentation/devicetree/bindings/input/syna,rmi4.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/input/syna,rmi4.yaml b/Documentation/devicetree/bindings/input/syna,rmi4.yaml
index fb4804ac3544..34bcc25135e5 100644
--- a/Documentation/devicetree/bindings/input/syna,rmi4.yaml
+++ b/Documentation/devicetree/bindings/input/syna,rmi4.yaml
@@ -57,6 +57,8 @@ properties:
   vdd-supply: true
   vio-supply: true
 
+  wakeup-source: true
+
   rmi4-f01@1:
     type: object
     additionalProperties: false

-- 
2.56.1

