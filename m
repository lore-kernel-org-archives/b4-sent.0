From: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
Subject: [PATCH v2 0/7] arm64: dts: qcom: IdeaCentre Mini 01Q8X10 Hamoa +
 Purwa
Date: Wed, 16 Dec 2026 12:23:45 +0100
Message-Id: <20261216-x1-ideacentre-mini-prettify-v2-0-83980f537640@oldschoolsolutions.biz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42OQQ6DIBREr2JY9zeIWqGr3qNxgfKtP7HQADVaw
 91LPUGXbyZ5MzsL6AkDuxY787hQIGcziFPBhknbBwKZzExwceGKN7CWOUE9oI0e4UmW4OUxRho
 30I2pamWkauqRZUMuRloP+73LPFGIzm/H2FL+0v+8SwkclJatlEK1Vd/f3GzCMDk3Bze/Y/4cz
 j19WJdS+gLSMgXb0wAAAA==
X-Change-ID: 20260905-x1-ideacentre-mini-prettify-a5d349d8954f
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Mostafa Saleh <smostafa@google.com>, 
 Jens Glathe <jens.glathe@oldschoolsolutions.biz>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797420251; l=3867;
 i=jens.glathe@oldschoolsolutions.biz; s=20240919; h=from:subject:message-id;
 bh=+nfrxdrmD+Tze2hTHAYnSR459IFhUxae/r8CTtIigpU=;
 b=lNQkTKLNB5tA80949SObet8iHIV3oqKzgZFNpSl3lnY2vbGyf9PiEauzzQ/H1GfNICphvu5V+
 y/e16QLDvXKCbBV5aXitFpZOJqlVgs0wnTtFdwiylRbsqn2lsVJUGWM
X-Developer-Key: i=jens.glathe@oldschoolsolutions.biz; a=ed25519;
 pk=JcRJqJc/y8LsxOlPakALD3juGfOKmFBWtO+GfELMJVg=
X-Endpoint-Received: by B4 Relay for jens.glathe@oldschoolsolutions.biz/20240919 with auth_id=216
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The IdeaCentre Mini 01Q8X10 (board 91B6) comes with Hamoa (X1E80100) or
Purwa (X1P42100 / X1-26-100). Same chassis, different silicon, so Stubble
and the DTB loader need distinct compatibles. Split the board into
x1-lenovo-ideacentre-mini-01q8x10.dtsi plus thin leaves; both keep
lenovo,ideacentre-mini-01q8x10 as fallback (already on the qcom_scm
allowlist, no change there):

  lenovo,hamoa-ideacentre-mini-01q8x10, lenovo,ideacentre-mini-01q8x10,
  qcom,x1e80100

  lenovo,purwa-ideacentre-mini-01q8x10, lenovo,ideacentre-mini-01q8x10,
  qcom,x1p42100

The rest fixes the common DTSI for both boxes:
- Hamoa EL2 DTB, like the other Hamoa boards.
- One 3.3 V rail (TLMM 18) powers both M.2 slots, so one regulator
  for pcie6a and pcie3.
- DMIC sample rate on lpass_vamacro (no mics, but it provides fsgen).
- Drop the unpopulated PTN3222 repeater for usb_mp port 1.

UCM [1] and AudioReach topology [2] are online, too.

Tested on:
- IdeaCentre Mini 01Q8X10, Purwa (X1-26-100), 91B6
- Hamoa: compile-tested only

[1]: https://github.com/alsa-project/alsa-ucm-conf/pull/843
[2]: https://github.com/linux-msm/audioreach-topology/pull/74

Signed-off-by: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
---
Changes in v2:
- Rebased onto next-20261211
- 3: Makefile fix, v1 clobbered the purwa-iot-evk-el2 rule. Delete
  pmc8380_6_die_temp too. Konrad's R-b dropped (patch changed).
  Reported by Sashiko [3] and Mostafa [4].
- 4: Makefile layout adapted, R-b kept.
- 5: rewritten. v1's PMC8380_3 GPIO5 + 2 s delay + always-on was wrong.
  TLMM 18 gates both slots, same as on the IdeaPad Slim 3 15Q8X10 [5].
  One regulator, no delay or always-on needed (Konrad [6], Sashiko [7]).
- 6: sound-name-prefix hunks dropped, hamoa.dtsi has them now (Konrad
  [8]). Retitled. Tested-on tag is plain text now (Konrad [6]).
- 7: rewritten. The port 1 repeater is not missing, it sits at 0x4b,
  not 0x4f (Konrad [9], Sashiko [10]).
- Acked-by Krzysztof (1), Reviewed-by Konrad (2, 4).
- Link to v1: https://lore.kernel.org/r/20260905-x1-ideacentre-mini-prettify-v1-0-9a87882973bb@oldschoolsolutions.biz

[3]: https://patch.msgid.link/20260905094245.0320B1F00A3D@smtp.kernel.org
[4]: https://patch.msgid.link/ap_qwdz-3WibXRjq@google.com
[5]: https://github.com/jglathe/linux_ms_dev_kit/issues/112
[6]: https://patch.msgid.link/6f14d260-b8c2-438f-957c-8a169e19bce7@oss.qualcomm.com
[7]: https://patch.msgid.link/20260905093608.2DBF51F00A3D@smtp.kernel.org
[8]: https://patch.msgid.link/1db9a798-4935-4fe7-a2a7-a66791e75a6a@oss.qualcomm.com
[9]: https://patch.msgid.link/60638819-77e0-4d7e-84d0-00afa430b398@oss.qualcomm.com
[10]: https://patch.msgid.link/20260905093945.555901F00A3D@smtp.kernel.org

---
Jens Glathe (7):
      dt-bindings: arm: qcom: Distinguish IdeaCentre Mini 01Q8X10 SKUs
      arm64: dts: qcom: Split IdeaCentre Mini into a common DTSI
      arm64: dts: qcom: Add Purwa IdeaCentre Mini 01Q8X10
      arm64: dts: qcom: ideacentre-mini: Build the Hamoa EL2 DTB
      arm64: dts: qcom: ideacentre-mini: Use one 3V3 rail for both M.2 slots
      arm64: dts: qcom: ideacentre-mini: Set the VA macro DMIC sample rate
      arm64: dts: qcom: ideacentre-mini: Fix the usb_mp port 1 repeater address

 Documentation/devicetree/bindings/arm/qcom.yaml    |   11 +-
 arch/arm64/boot/dts/qcom/Makefile                  |   10 +
 .../qcom/hamoa-lenovo-ideacentre-mini-01q8x10.dts  | 1190 +-------------------
 .../qcom/purwa-lenovo-ideacentre-mini-01q8x10.dts  |   45 +
 .../qcom/x1-lenovo-ideacentre-mini-01q8x10.dtsi    | 1180 +++++++++++++++++++
 5 files changed, 1250 insertions(+), 1186 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20260905-x1-ideacentre-mini-prettify-a5d349d8954f

Best regards,
-- 
Jens Glathe <jens.glathe@oldschoolsolutions.biz>

