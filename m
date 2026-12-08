From: David Heidelberg <david@ixit.cz>
Subject: [PATCH 0/2] power: Enable MAX17201 fuel gauge for Pixel 3 / 3 XL
Date: Tue, 08 Dec 2026 17:44:32 +0100
Message-Id: <20261208-pixel3-max1720x-v1-0-827edcc51ca5@ixit.cz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMywqAIBCF4VeJWSeoSbdXiRZZY010QysE6d0zW
 n5wzh/AoSV0UCcBLN7kaN8iRJpAP3XbiIyGaJBc5kLykh3kccnY2nlRSO4ZlloZrXRWcQXxdVg
 0cfIVm/a3u/SM/fll4HleuOvO+nMAAAA=
X-Change-ID: 20261208-pixel3-max1720x-e8b4fb4b3904
To: Sebastian Reichel <sre@kernel.org>, 
 Dimitri Fedrau <dimitri.fedrau@liebherr.com>, 
 Dimitri Fedrau <dima.fedrau@gmail.com>, 
 Thomas Antoine <t.antoine@uclouvain.be>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Sebastian Reichel <sebastian.reichel@collabora.com>, 
 linux-pm@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=619; i=david@ixit.cz;
 h=from:subject:message-id; bh=MmqcCHz3/bi4cch4Z/w93VwhsM9IfVT/vRSZNOeZQJo=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGDP1p3DzDMDap5EpBgH1lLUvRcNrwythZUD7q
 +zZR5DGyiGJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxgz9QAKCRBgAj/E00kg
 cqttD/9E24F8A2+KftrSzJ+514JAOM8e8mKj77n+fyI/4tgNKrJVuvvIq0cAbhMGpxtu6OAWcxB
 5KlJa83paLCMWc43V4cI3Jdt2xdDWhlMA3sNM2WxfiVqvy1m4Rzrrcy2iiLBqayQrcOLFNAdaIp
 rlYd4IGvTLdraflDVhaPDmF+1iXMDw76KYuBd7ouadCe3vl8AGjM2nWbEAraUUASuLt/UccDGtO
 C6hbFiSTWHH/Xf5T6hbroMaztTg6YRajkOwU0SOSRmghtbFxq2PrVEhmsEbNWCcPwUVWUxTpM06
 bMIUec25q64PRCJd5KX6vozCuOLhEbyTxq2at5JwcSbHPrtbep6Ku0JLnj3FTGLfYqDmjB03l7T
 h21cFw1k+rVrNvP4Ag0SXMMUCOYT4Atzmtz4CrzQlX9FcyXSyy6xVwZmVnc8vQEg0V2ocTQuMcr
 vgAYji0xQPOF4m1pjclmtz9Jzr5HneFGYqTTAMCQ0h8itWGA6vTG4qrPFCdEhbTFtjPNnHHwJWF
 hvQXsHLcny77zErTf3wfo26puhfyQZqaldRf+nI/SFK/1u9nb+0HDyU9Gs3HUoseRLnjd3Hdcbh
 XAlOgdhhav/J8Q74upUK0XhJhKprqE3pfUu0xKo1BYB1OWu+J+jpzoKhk2iKUMSjdXS6HxlkCy3
 p9MWa5nOWKQaByQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Pixel has two fuel gauge drivers, this one is used as the primary one.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
David Heidelberg (2):
      arm64: dts: qcom: sdm845-google: Add MAX17201 fuel gauge
      arm64: defconfig: Enable Maxim MAX1720x fuel gauge

 arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi | 30 ++++++++++++++++++++++
 arch/arm64/configs/defconfig                       |  1 +
 2 files changed, 31 insertions(+)
---
base-commit: 6596e9f6d420bacc107f1a9f1951242cf494066a
change-id: 20261208-pixel3-max1720x-e8b4fb4b3904

Best regards,
--  
David Heidelberg <david@ixit.cz>

