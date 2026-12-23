From: Devon Openheim <devopenm@proton.me>
Subject: [PATCH v2 0/4] media: venus: add support for Qualcomm MSM8937
Date: Wed, 23 Dec 2026 12:13:22 +0100
Message-Id: <20261223-b4-msm8937-venus-v2-0-f29e4eb6e7ec@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/2WOQQ7CIBBFr2JYixZskbryHqYLoNMWk0LDUKJpe
 ndLjSuXb+bP+7MQhGABye2wkADJovVuA348EDMo1wO17caEF1wwzhnVJR1xlPXlShO4GWkllCz
 qSgjVtWQ7mwJ09rUrH82XcdZPMDF7ckIrBKqDcmbIIx9sb915VBgh5P1gMfrw3n9KLHt+9fy/P
 jFaUC5qI4UupebyPgUfvTuNQJp1XT+0ZOMP4gAAAA==
X-Change-ID: 20261221-b4-msm8937-venus-56a809566afd
To: Bryan O'Donoghue <bod@kernel.org>, 
 Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Barnab=C3=A1s_Cz=C3=A9m=C3=A1n?= <barnabas.czeman@mainlining.org>, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798024477; l=4598;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=fJ9agBI1JCTrnTvXgEAqVCtdTD+eMaEIM4G4ou7CqaM=;
 b=Rg1BDbL784xN9CrezzQJ60AAtWmqQlOXmImEIzirRte6xlmEQlCEbxYORheMk9XT3zU6MEH5i
 6jD9H9or4U0Celdoq6TGIxgapd1p3+xW3T2jbCELIuERI2YOjql2LUS
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds Venus hardware video encode and decode support for
Qualcomm MSM8937:

1. Document the qcom,msm8937-venus devicetree binding schema.
2. Wire up opp_pmdomain and OPP table registration in core_get_v1()
   (and drop the OPP vote on power-off in core_power_v1()), clean up
   dynamically added OPPs on failure/remove, and guard vdec_power_v3() /
   venc_power_v3() against pulsing wrapper power control when
   vcodec0_clks / vcodec1_clks are unused.
3. Add MSM8937 frequency, bandwidth, and resource tables using
   HFI_VERSION_3XX, the "cx" OPP power domain, and the default
   qcom/venus-3.0/venus.mbn firmware in the venus driver.
4. Add the disabled-by-default video-codec@1d00000 node (with the
   RPMPD_VDDCX "cx" power domain) and OPP table to msm8937.dtsi, and
   switch iommu-ctx@16000 (VENUS_NS) to qcom,msm-iommu-v1-sec so
   qcom_iommu_sec_ptbl_init() runs before PAS authentication.

Runtime dependency: this series depends at runtime on the separate
gcc-msm8917 clock fix series (clk: qcom: gcc-msm8917: fix Venus
vcodec0 clock configuration) authored by Barnabás Czémán, which fixes
the vcodec0_clk_src parent map and marks gcc_venus0_core0_vcodec0_clk
with BRANCH_HALT_SKIP:

https://patch.msgid.link/20261221-b4-gcc-msm8917-venus-clks-v1-0-3ce1fb96cab8@proton.me

Tested on Motorola Moto G5S (motorola-montana, MSM8937) running Linux
7.4.0 with the separate gcc-msm8917 clock fixes applied:
- Default qcom/venus-3.0/venus.mbn firmware and 4 MiB venus_mem region
  initialized cleanly with iommu sec page table size 135168.
- /dev/video0 (encoder) and /dev/video1 (decoder) registered cleanly
  with unpatched mainline hfi_parser.c.
- mpv --hwdec=v4l2m2m-copy decoded 720p30 H.264 cleanly to EOF with
  zero Venus, HFI, or IOMMU errors in dmesg.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
Changes in v2:
- Add a prep patch in pm_helpers.c to wire up opp_pmdomain attachment
  and OPP table registration in core_get_v1() (extracting
  core_opp_table_get() from core_get_v4()), drop the performance state
  vote on power-off in core_power_v1(), and clean up dynamically added
  OPPs on error or remove via dev_pm_opp_remove_all_dynamic() and
  devm_add_action_or_reset().
- Guard vdec_power_v3() and venc_power_v3() to return 0 without pulsing
  WRAPPER_VDEC_VCODEC_POWER_CONTROL / WRAPPER_VENC_VCODEC_POWER_CONTROL
  when vcodec_clks_num is 0 or vcodec0_clks[0] / vcodec1_clks[0] is
  NULL (single-core SoCs declaring vcodec0_core in vcodec_clks).
- Add the "cx" (RPMPD_VDDCX) power domain to qcom,msm8937-venus.yaml,
  msm8937_res (.opp_pmdomain / .opp_pmdomain_num), and msm8937.dtsi.
- Reorder properties, required, and examples in
  qcom,msm8937-venus.yaml into canonical DT order.
- Drop Krzysztof Kozlowski's v1 Reviewed-by tag from patch 1
  (qcom,msm8937-venus.yaml) because v2 adds the cx power domain
  (maxItems: 2 -> 3) and reorders properties.
- Update msm8937_freq_table, msm8937_bw_table_enc, and
  msm8937_bw_table_dec in core.c per Barnabás Czémán's review of v1
  patch 2/3: compute worst-case encoding loads as floor(freq / 2316)
  from downstream qcom,profile-enc (rather than 0, since load_scale_v1()
  pins any non-zero load to 360 MHz when loads are 0), replace the
  qcm2290-derived bandwidth tables with the downstream MSM8937 tables
  sorted descending (moving 72000 before 48600 so mbs_to_bw() selects
  VGA60 accurately), and zero the 10-bit bandwidth columns (10-bit is
  unsupported on MSM8937).
- Note on gcc_venus0_core0_vcodec0_clk HW_CTRL warning: already handled
  by the BRANCH_HALT_SKIP fix in the linked gcc-msm8917 clock fix
  series (Series 1).
- Link to v1: https://patch.msgid.link/20261222-b4-msm8937-venus-v1-0-269c86b48b28@proton.me

---
Devon Openheim (4):
      dt-bindings: media: qcom: Document MSM8937 Venus
      media: venus: pm_helpers: support OPP pmdomain on v1/v3 and guard v3 power control
      media: venus: add MSM8937 resources
      arm64: dts: qcom: msm8937: add Venus video codec node

 .../bindings/media/qcom,msm8937-venus.yaml         | 106 +++++++++++++++++++++
 arch/arm64/boot/dts/qcom/msm8937.dtsi              |  50 +++++++++-
 drivers/media/platform/qcom/venus/core.c           |  68 +++++++++++++
 drivers/media/platform/qcom/venus/pm_helpers.c     |  84 ++++++++++++----
 4 files changed, 289 insertions(+), 19 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261221-b4-msm8937-venus-56a809566afd

Best regards,
--  
Devon Openheim <devopenm@proton.me>

