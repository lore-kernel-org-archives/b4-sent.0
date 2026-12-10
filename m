From: Devon Openheim <devopenm@proton.me>
Subject: [PATCH 0/2] ASoC: Convert CS35L35 binding to DT schema and fix
 Class H OF parsing
Date: Thu, 10 Dec 2026 03:23:24 +0100
Message-Id: <20261210-cs35l35-yaml-bindings-v1-0-cbfa4f687c12@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ6CMBBA4auQWTtJ6aT+cBXDoi0jjoFCOmA0h
 Ltbdfkt3ttAOQsrNNUGmZ+iMqWC+lBBvPvUM0pXDNbYY23NBaOSG8jh248DBkmdpF7xZJzjSGd
 DgaC0c+abvH7fa/u3ruHBcfnOYN8/BFOtxnkAAAA=
X-Change-ID: 20261209-cs35l35-yaml-bindings-7055ec3803b3
To: David Rhodes <david.rhodes@cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, patches@opensource.cirrus.com, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796869405; l=1538;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=FnFeNgNqFLjjJz5pwcThGUNIgBY7c7kmTK7mckZQw5w=;
 b=5fXtRDZ84wszoRX4GxR6rjglzpvw/1YKXni/BrVMeLZDif15gu/c5agAowglQGnC4ZlLvgRoL
 ByR4huNNaD/B7DFsfQE5iZ8ee4XAewT3EOcc1JLDxdEC1Z4PdQGNqVr
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series converts the Cirrus Logic CS35L35 devicetree binding
from txt to DT schema, and fixes two OF-parsing bugs in the driver
found while converting:

1. The new cirrus,cs35l35.yaml binding documents all properties
   read by cs35l35.c, with ranges derived from the register masks
   in cs35l35.h. It fixes the cirrus,bst-pdn-fet-on typo from the
   old txt binding (the driver reads cirrus,boost-pdn-fet-on),
   the cirrus,classh-headroom-millivolt example typo (the driver
   reads cirrus,classh-headroom), and the 3-byte cirrus,imon
   example (the driver reads 4 bytes). It also adds
   #sound-dai-cells.

2. cs35l35_handle_of_data() read cirrus,classh-bst-overide from
   the parent node instead of the cirrus,classh-internal-algo
   child node, and read cirrus,classh-bst-max-limit twice.
   Fix the node lookup and remove the duplicate read.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
Devon Openheim (2):
      ASoC: dt-bindings: cirrus,cs35l35: Convert to dtschema
      ASoC: cs35l35: Fix classh-bst-overide node lookup and duplicate read

 .../devicetree/bindings/sound/cirrus,cs35l35.yaml  | 320 +++++++++++++++++++++
 .../devicetree/bindings/sound/cs35l35.txt          | 181 ------------
 sound/soc/codecs/cs35l35.c                         |  10 +-
 3 files changed, 321 insertions(+), 190 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261209-cs35l35-yaml-bindings-7055ec3803b3

Best regards,
--  
Devon Openheim <devopenm@proton.me>

