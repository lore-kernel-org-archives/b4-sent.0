From: David Heidelberg <david@ixit.cz>
Subject: [PATCH v10 0/2] Input: support for STM FTS5
Date: Thu, 10 Dec 2026 00:07:22 +0100
Message-Id: <20261210-stmfts5-v10-0-e3b112c55617@ixit.cz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/13Qy07DMBAF0F9BXmM0M36MzYr/QCziF/WCFiVRV
 Kj67zhFqpMuZ+xzNboXMeWx5km8Pl3EmJc61dOxDQjPTyIehuNnljW1hSAgC4RaTvNXmScjg2a
 FWEJiRaL9/h5zqedb1PtHmw91mk/jzy15wXX7n6EA7xkLSpBEURsX/BCte6vnOr/EX7EmLLRRa
 LqiphhCdCpnbzzulepKg+pKNWXSwNbFkggelN4q35VuyuqSbXviFMxema4cQlemKYisOHnynu1
 e2a482K7seiGUUOxQHONDG7xV3BU3pQejlMOYQD0ot1G06dCtF5ZYtM8UnSl75e8KkTYdeolSD
 YE0x6QoQlfX6/UPDD1SNE0CAAA=
X-Change-ID: 20260214-stmfts5-b47311fbd732
To: Abel Vesa <abelvesa@kernel.org>, 
 Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 Bjorn Andersson <andersson@kernel.org>, Conor Dooley <conor+dt@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Henrik Rydberg <rydberg@bitmath.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>, Rob Herring <robh@kernel.org>
Cc: Petr Hodina <petr.hodina@protonmail.com>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-arm-msm@vger.kernel.org, 
 linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-stm32@st-md-mailman.stormreply.com, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>, 
 Marco Mattiolo <marco.mattiolo@hotmail.it>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Abel Vesa <abel.vesa@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=5301; i=david@ixit.cz;
 h=from:subject:message-id; bh=TAhjP+RD0gcTdQyOTe1nJN/60tHNsqoXqUvAI+yTG5U=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGd8sVrulKhupqDShEO/yG0ghwbYYZLuw/3jpD
 90enu1g7YWJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxnfLAAKCRBgAj/E00kg
 cp8DEACHUcxp04FNRsDVrXLM1IwBexMrVYhYMVCPB6YAaraeBXpiMFSj37YkJelXIzuEwskL33V
 M+IzVX1EdZYU09C9veDCbTm+RhML6Sp0ZNvN9j0ajRxwxNr6qZgybqgwOW/Y+n5il3lvHZek9hh
 xpvuz8AlPaJIvAJAx43utyEzWt48UyUKkfogOnrm5ok1LI+13t7pml5mrJizGFAx6OxtW08LoRL
 4X1nf8voFnJdX1dzhPdKFioFq3iQGQY1jeB9r2UOiHzH2cJtmBBWLY1xgWko9Yj+rM9qXeenPpi
 LQC7GZc/xgsYvgO8XwACV0ckGab3cAauxDO/Oz+uzldM7CtR2QoyYOC2boU/1sxx+rMY2cHTWMA
 DBaGPe8VrkRPc7aEFRFM6B56Ccg+pIWzxLDKWqlLk/an9xtMuu8uOJ35LmlIK5eDGktchy7wK/T
 8OSPiJ7ebXT+nFxBbl17lLZax/AURiz7mAm3wnNyN20msyu2/fIJC4SldFTTHn4uZ9E6jPQIk0K
 Z8UA/BwZMKY75PuUnN7m90v/87+7xbFPZY7hIPN/m7KTn3UhczafFqJtKuL2JY9o0p2ylCmlUol
 SZ213M2OZpWr+uB3Bbjqcfj+Z2ddJw1w9akW5019UEkFKVOeQEDNZBH3xbJuJt6xQO6qAbkWPaT
 OJnN3yS07OAXe9g==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Note: v10 sent to prevent imediate changes due to Pixel 3 XL touchscreen
upstreaming, so let's do the pin grouping here.

Used on various phones. Minimal viable driver.

Includes device-tree enabling touchscreen on Pixel 3.
Also, tested on Xiaomi Mi 8 (device-tree is not yet inside the mainline).

What is missing:
 - switching between AP and SLPI mode (to be able to wake up phone by touch)
 - firmware loading
 - anything above basic touch

Signed-off-by: David Heidelberg <david@ixit.cz>
---
Changes in v10:
- Imported Marco's patch to group the pins, so we don't change it just
  after merging with Pixel 3 XL touchscreen support.
  In the stmfts5 node changed the pinctrl to the group pin.
- Rebased against next-20261208.
- Link to v9: https://patch.msgid.link/20261123-stmfts5-v9-1-3ab247cd32c0@ixit.cz

Changes in v9:
- Only Device-tree patch remains, rebased against next-20261120.
- Link to v8: https://patch.msgid.link/20260925-stmfts5-v8-0-0fcf49e2c85f@ixit.cz

Changes in v8:
- Split DT binding example changes into own commit (Krzysztof, Dmitry)
- Refectored the stmfts_power_on fix. (Dmitry)
- Added ABS_MT_TOOL_TYPE. (Dmitry, Sashiko)
- Link to v7: https://patch.msgid.link/20260907-stmfts5-v7-0-4a53381cd038@ixit.cz

Changes in v7:
- Added 'Input: stmfts - wait for controller ready after reset',
  the waiting is done for both FTS4 and FTS5, similarly to the
  downstream driver. Should improve reliability everywhere.
- Link to v6: https://patch.msgid.link/20260906-stmfts5-v6-0-50fbf6af8718@ixit.cz

Changes in v6:
- Enable only the multi-touch scan on FTS5 sense-on (0xff was wrong,
  only 0x01 is needed. This broke Xiaomi Mi 8 toucschreen).
- Fixed Y-coordinate comments. (Dmitry)
- Corrected event[0] parsing. (Dmitry)
- Dropped checking < 0 on unsigned area. (Dmitry)
- Dropped unnecessary i2c writes after reset. Verified against
  downstream driver. (Dmitry, Sashiko)
- Added pieces for supporting non-OF integration. (Sashiko)
- Shared input open/close into one impl. (Dmitry).
- Link to v5: https://patch.msgid.link/20260810-stmfts5-v5-0-0c737d929976@ixit.cz

Changes in v5:
- 3.3V is analog, 1.8V is digital supply. Fix that.
- Name the error variables "err" (Dmitry)
- Use scoped_guard() for ->running, and only set it once the scan
  mode has actually been enabled. (Dmitry)
- Use i2c_master_send() instead of open-coding a single-message
  i2c_transfer(). (Dmitry)
- Drivers may report coordinates outside the declared min/max, so
  remove the clamping. (Dmitry)
- BTN_TOUCH and INPUT_PROP_DIRECT are already set up by
  input_mt_init_slots(..., INPUT_MT_DIRECT). (Dmitry)
- Let the input core track contacts: drop the touch_id/stylus_id
  bitmaps and the hand-rolled BTN_TOUCH reporting, and sync the frame
  once per interrupt with input_mt_sync_frame() instead of calling
  input_sync() per contact event. The controller pushes contacts one
  by one into the event FIFO and only resends the ones that changed,
  so INPUT_MT_DROP_UNUSED is wrong here and is dropped as well. (Dmitry)
- Restore the FTS4 interrupts accidentally dropped by introduction of
  FTS5.
- mode-switch-gpios isn't required with stmfts5. Some designs, such as
  Xiaomi Mi 8, has no such GPIO connected and is limited to AP mode.
- Nit: updated example to use interrupts-extended.
- Nit: (maximum x/y coordinate reported + 1), corrected example.
- Link to v4: https://lore.kernel.org/r/20260409-stmfts5-v4-0-64fe62027db5@ixit.cz

Changes in v4:
- Wrap everything below enabling the supplies into stmfts_configure()
  to avoid bunch of gotos to power off on error (Dmitry T.)
- Finished chip specific ops and removed is_fts5. (Dmitry T.)
- Link to v3: https://lore.kernel.org/r/20260403-stmfts5-v3-0-5da768cfd201@ixit.cz

Changes in v3:
- s/touchscreen_pins/touchscreen_irq_n. (Konrad)
- Use interrupts-extended. (Konrad)
- Fixed rebase conflict against 8665ceb926ec ("Input: stmfts - use guard notation when acquiring mutex")
- Rename switch-gpios to mode-switch-gpios.
- Do not define properties in if:then: branches. (Krzysztof)
- Link to v2: https://lore.kernel.org/r/20260315-stmfts5-v2-0-70bc83ee9591@ixit.cz

Changes in v2:
- Fix typo in the binding s/switch-gpio/switch-gpios/.
- Deduplacate allOf. (Rob yamllint)
- Add missing S-off-by. (Dmitry B.)
- Dropped irq-gpios as it's not needed. (Konrad)
- Correct x and y touchscreen area size. (Konrad)
- Correct reset introduction commit description. (Krzysztof)
- Partially implemented chip specific ops. (Dmitry T.)
- Separeted license naming cleanup into separate commit (Dmitry T.)
- Link to v1: https://lore.kernel.org/r/20260301-stmfts5-v1-0-22c458b9ac68@ixit.cz

---
Marco Mattiolo (1):
      arm64: dts: qcom: sdm845-google: Group touchscreen pins, add mode-switch pin

Petr Hodina (1):
      arm64: dts: qcom: sdm845-google: Add STM FTS touchscreen support

 .../arm64/boot/dts/qcom/sdm845-google-blueline.dts | 19 ++++++++++++-
 arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi | 31 ++++++++++++++--------
 2 files changed, 38 insertions(+), 12 deletions(-)
---
base-commit: 9506959bd8b31926e29de94eb4edadf4ff2b1653
change-id: 20260214-stmfts5-b47311fbd732

Best regards,
--  
David Heidelberg <david@ixit.cz>

