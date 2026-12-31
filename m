From: Soheyb Boulaa <commits@soheyb.dev>
Subject: [PATCH v4 0/3] phy: exynos5-usbdrd: fix HS phy init count on
 Exynos2200
Date: Thu, 31 Dec 2026 15:52:25 +0100
Message-Id: <20261231-phy-exynos2200-init-v4-0-c70b649173f1@soheyb.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ5EQBBA4atIrVXSXZgJVxELP2WURZMuhIi7a
 2b5Ld47QdkLKxTRCZ43UZlcQBpH0A61+zFKFwxk6GMpsTgPB/J+uEmJjEFxsiCllupvn2VNbiG
 Us+de9vdaVn/r2ozcLs8KrusGTM+/n3cAAAA=
X-Change-ID: 20261231-phy-exynos2200-init-2412a7f55b91
To: Vinod Koul <vkoul@kernel.org>, Krzysztof Kozlowski <krzk@kernel.org>
Cc: Neil Armstrong <neil.armstrong@linaro.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Peter Griffin <peter.griffin@linaro.org>, 
 Alim Akhtar <alim.akhtar@samsung.com>, 
 Ivaylo Ivanov <ivo.ivanov.ivanov1@gmail.com>, linux-phy@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Soheyb Boulaa <commits@soheyb.dev>, 
 Sashiko <sashiko-bot@kernel.org>, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3418; i=commits@soheyb.dev;
 h=from:subject:message-id; bh=PM1q86i2RPX4vDvqEbHRAm+QPun4u3imMxwv5ySt3yY=;
 b=owGbwMvMwCVm2Sc2W/aqVjjjabUkhmyzHN3N7tMurS8xeMuZcfJ0Stvq3/eqWv48XXZlTWK53
 +bdkRZ3O0pZGMS4GGTFFFlUOw/JL2tjndIU0iIDM4eVCWQIAxenAEwkJJaRYUWviNDMkJkrH6h7
 fff7mvTboqgxZV+naHPBbGOrvtg71gz/7GebtJxnN1nYuvtxWoP8laigFS1MfjsnaWtKXRKxK3B
 mBAA=
X-Developer-Key: i=commits@soheyb.dev; a=openpgp;
 fpr=2589C21FA68605948254841C398E169B1DD52A57
X-Endpoint-Received: by B4 Relay for commits@soheyb.dev/default with auth_id=2064
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The UTMI phy of Exynos2200 initializes the high-speed (eUSB2) phy but
never exits it, so the high-speed phy is not set up again after it lost
power in system sleep (patch 3, v1 [1]).

Sashiko's review of v1 [2] found two error paths that v1 leaves wrong: a
failed init of the high-speed phy is ignored, so the exit that follows
takes its init count below zero; and the high-speed phy exits before
the steps of the UTMI exit that can fail, so a failed exit leaves the
UTMI phy initialized and the high-speed phy not. Patch 2 returns the
init error, and patch 3 exits the high-speed phy last. Patch 1 undoes
the UTMI init when the clocks fail to enable, and patch 2 does so when
the high-speed phy fails.

Mani asked on v3 1/3 whether the place of the error check has a reason:
the clocks go off on both paths, so the result of the phy-specific init
is checked once they are disabled. Patch 3 keeps its stable tag, but its
error path relies on patch 2: alone, a failed init followed by an exit
takes the init count of the high-speed phy below zero. The tag can go
there too.

Changes in v4:
- move the check of the phy-specific init's result from patch 1 to
  patch 2 (Mani); the code after the series is that of v3
- drop the stable tag from patches 1 and 2 (Mani)
- add Mani's Reviewed-by to patches 2 and 3
- patch 2 takes that check, a hunk added since Mani's Reviewed-by
- rebase on next-20261229, no conflict
- use commits@soheyb.dev in From and Signed-off-by; no code change
- Link to v3: https://lore.kernel.org/all/20261114064400.45572-1-soheyb_boulaa@proton.me/

Changes in v3:
- full name in From and Signed-off-by, as Vinod asked [3]; no code
  change
- Link to v2: https://lore.kernel.org/all/20261111032309.3365794-1-soheyb_boulaa@proton.me/

Changes in v2:
- patch 1, new: undo the init on failure
- patch 2, new: return the init error of the high-speed phy
- patch 3: exit the high-speed phy last, once the rest of the exit has
  succeeded; drop the comment (Ivaylo); the Acked-by of v1 is left
  out, since the exit has moved

Tested on a Google Pixel 9 (Tensor G4), an out-of-tree port on 7.3-rc7
that uses the Exynos2200 phy ops and powers USB off in system sleep:
USB comes back after each sleep, and with each error path forced by a
test-only switch, both init counts stay balanced. Not tested on
Exynos2200 hardware. The tests ran with v2, whose code this series ends
in; v4 was built patch by patch on next-20261229 (arm64, clang, W=1),
not run.

An AI coding assistant helped write the code and the changelogs.

[1] https://lore.kernel.org/all/20261109221522.2796426-1-soheyb_boulaa@proton.me/
[2] https://lore.kernel.org/linux-phy/sashiko-outbox-205724@kernel.org/
[3] https://lore.kernel.org/linux-phy/avcPwEEAfCstmORh@parshuram/

Signed-off-by: Soheyb Boulaa <commits@soheyb.dev>
---
Soheyb Boulaa (3):
      phy: exynos5-usbdrd: power the Exynos2200 phy down when its init fails
      phy: exynos5-usbdrd: return the Exynos2200 high-speed phy init error
      phy: exynos5-usbdrd: fix HS phy init count imbalance on Exynos2200

 drivers/phy/samsung/phy-exynos5-usbdrd.c | 28 ++++++++++++++++++++++------
 1 file changed, 22 insertions(+), 6 deletions(-)
---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20261231-phy-exynos2200-init-2412a7f55b91

Best regards,
--  
Soheyb Boulaa <commits@soheyb.dev>

