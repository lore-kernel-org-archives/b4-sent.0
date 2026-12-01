From: David Heidelberg <david@ixit.cz>
Subject: [PATCH v5 0/9] Pixel 3 XL display panel support
Date: Tue, 01 Dec 2026 11:06:57 +0100
Message-Id: <20261201-crosshatch-panel-v5-0-fe5a8c0a7fb2@ixit.cz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/23NTU7DMBCG4atUXuPKnvgvrLhHxcIZj4kRSio7j
 QpV7o7TSqVAlp80zzsXVignKux5d2GZ5lTSONShn3YMez+8EU+hbgYCjHBCcsxjKb2fsOdHP9A
 HFwbJedPGzkZW2TFTTOdr8vB62+XUvRNOa2e96FOZxvx5/TnL9e6Wb0H8z8+SCx7IUKslBN+al
 3RO0x6/2Bqf4ZGrDQ6VCxc02i5aiPibN3cupXAbvKnc2RAUoYoW/3D1wEFvcFW5BOEDake2sT9
 8WZZvI0y9zn0BAAA=
X-Change-ID: 20260801-crosshatch-panel-06ce8a69fb7f
To: Dzmitry Sankouski <dsankouski@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Marco Mattiolo <marco.mattiolo@hotmail.it>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Petr Vorel <petr.vorel@gmail.com>, dri-devel@lists.freedesktop.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Abel Vesa <abel.vesa@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2631; i=david@ixit.cz;
 h=from:subject:message-id; bh=kAuz2mLbOy+S73vQLuDKiC7jeHH+97r2QC3dpPLA5zg=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrDpxDI8bmQ94lqhIFgBS5nL6lOdSUFtIgZVBNc
 +c4HUML8LeJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaw6cQwAKCRBgAj/E00kg
 cpL6EACuLPMLNYo1PNH7qGR6FWTBKIpcw+0/4P0JR+6QttEwLPOXpriIPHqdhIM/YVwXkoUuK9z
 89lgaOZgiwGdlFq43+jbVQYQm81+EEnwd259TKCYbVdwcyihA8J1tylAcLjPyUHaSUW2BtPfXJn
 IZxl1M7mVQXRYEbVDhYmQHPUx2Yg8UtwJ9dN5fZ+rehmwxHrXj2Em8iXQiWLG7BnnVyn5HJLC3t
 NnKLgdym5mIf3TB2udQn4tPf3nltqaLCR+nP7AmI6lPOB+PN1pB1HLiCFdTGGaR8SM4YRgngr/8
 b7NCqpH/6Y4SKNvNzDTJCeHW5Xm4hl10czRWPjemdCPXGZw9KiTew1uB7hLyBfuPr8Q2/v3pu7S
 4Jk1YE0VxvZzPogh9SpjyWgbA1dnYeNRqTr50qclKCAbfAmjri+WEFeok3sa6oKNmFok5s/vfaE
 +VxC8F44zHCDg8CZ1U/7kCYYTf3HdoN213H+BqY771dlMBn1LYsVu9nzeVgp8JcXx/myxjw6gev
 Nn5NSIbLaEVTUyKQgUsMvhDZrJcMnmQ9DEZJuzoMTWtF6Zwm8IPVNdCSqFL93pzgvFRy0E8T8M8
 n8bfvqro/Oq0mZtzDnothNPejCWb5ZBMH2Erjt4+EVW7SYSJZQbNUWWqYP0fMLUSQI0LYL5X5h2
 G1UQrJe3V68Uadg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Introduce Samsung AMB630QY01 (Google Pixel 3 XL) panel.

Includes refactoring and improvements to the S6E3HA8 DDIC which is also
used by Samsung S9 (Korea version).

Patches 7 and 9 switch to the new compatibles, so they must not reach
the qcom tree before the driver patches land.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
Changes in v5:
- nit: const -> enum (avoid changing the same lines twice). (Krzysztof)
- Add R-bs.
- Link to v4: https://patch.msgid.link/20261125-crosshatch-panel-v4-0-120adc58e737@ixit.cz

Changes in v4:
- Entire allOf goes after required: block. Now really. (Krzysztof)
- Improved wording of 1st commit. (Krzysztof)
- Link to v3: https://patch.msgid.link/20261108-crosshatch-panel-v3-0-87dd4ec4f7cc@ixit.cz

Changes in v3:
- Entire allOf goes after required: block. (Krzysztof)
- Expalin dt-bindings changes more explicitly. (Krzysztof)
- Dropped "Really assert reset on the failure" as requested by (Krzysztof)
- Not addressed: "No, this is wrong. You just broke all the users of
  this DTS.", due to non-existent usage outside of Linux and DTB for
  this device being shipped always together with the kernel.
- Link to v2: https://patch.msgid.link/20260924-crosshatch-panel-v2-0-08d5c7bf72fc@ixit.cz

Changes in v2:
- Rebase on top of next-20260923.
- Cosmetic fix s/Cosmtetic/Cosmetic/ fix in the commit msg. (Neil)
- Link to v1: https://patch.msgid.link/20260920-crosshatch-panel-v1-0-de6e9512da96@ixit.cz

---
David Heidelberg (9):
      dt-bindings: display: panel: s6e3ha8: Adjust to reflect the DDIC and panel used
      dt-bindings: display: panel: s6e3ha8: Add AMB630QY01 panel
      drm/panel: s6e3ha8: Introduce AMB577PX01 panel compatible
      drm/panel: s6e3ha8: Prepare for supporting multiple panels
      drm/panel: s6e3ha8: Correct the polarity logic within
      drm/panel: s6e3ha8: Assert reset GPIO in unprepare
      drm/panel: s6e3ha8: Add Samsung AMB630QY01 (Google Pixel 3 XL) panel
      arm64: dts: qcom: sdm845-samsung-starqltechn: Update panel compatible
      arm64: dts: qcom: sdm845-google-crosshatch: Add display panel

 .../bindings/display/panel/samsung,s6e3ha8.yaml    |  52 +++-
 .../boot/dts/qcom/sdm845-google-crosshatch.dts     |  60 +++-
 .../boot/dts/qcom/sdm845-samsung-starqltechn.dts   |   4 +-
 drivers/gpu/drm/panel/panel-samsung-s6e3ha8.c      | 304 +++++++++++++++++----
 4 files changed, 354 insertions(+), 66 deletions(-)
---
base-commit: 909ef7a9a30fa139e69e555e3606680f5cca7726
change-id: 20260801-crosshatch-panel-06ce8a69fb7f

Best regards,
--  
David Heidelberg <david@ixit.cz>

