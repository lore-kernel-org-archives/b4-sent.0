From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Subject: [PATCH 0/2] arm64: dts: qcom: qcs8550-ayaneo-pocket-ds: small
 board additions
Date: Thu, 17 Dec 2026 23:13:42 +0700
Message-Id: <20261217-pocketds-additions-v1-0-f7bb09360b0a@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM0QpAQBCF4VfRXNuyW1Z5FblYO4Oh0M6Skne3u
 PzqnP8CocAkUGcXBDpYeF0SdJ6BH90ykGJMBlMYq42u1Lb6mSKKcogc01pUYciX2lbWOYR03AL
 1fH7Rpv0tezeRj28J7vsBCXQz7XYAAAA=
X-Change-ID: 20261217-pocketds-additions-02ec51676aad
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797524024; l=698;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=BZmzQ1QZswSHoMSZfCvWWglj1baFcFGR233r12zHEOs=;
 b=sYzd/JzFosprR58o2KBVluDgqojwt08FGCdaI/7xoZ+f/4AKC/jDTXXQJy1Sdy4PtRrOnIMeG
 Ya8jAqCw2ZHDrsSLWWhqRZajvyzBjpgxPUHWyJJhKx7LEB4C4HjEqsF
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two small additions to the Pocket DS board DT, tested on the device.

The DTB is only built with the Makefile fix from the "build and PCIe
fixes" series.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
Alexandre Hamamdjian (2):
      arm64: dts: qcom: qcs8550-ayaneo-pocket-ds: set chassis-type
      arm64: dts: qcom: qcs8550-ayaneo-pocket-ds: add DisplayPort audio

 arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts | 17 +++++++++++++++++
 1 file changed, 17 insertions(+)
---
base-commit: 7689e5ba871e9f586cf016f475187f3a31f645bd
change-id: 20261217-pocketds-additions-02ec51676aad

Best regards,
--  
Alexandre Hamamdjian <azkali.limited@gmail.com>

