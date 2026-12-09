From: Andreas Paul <a.paul@paro-it.de>
Subject: [PATCH 0/2] ASoC: amd: Enable the internal microphone on ASUS
 Zenbook 14 UM3406GA
Date: Wed, 09 Dec 2026 21:10:54 +0100
Message-Id: <20261209-um3406ga-mic-v1-0-97c74a00ea5a@paro-it.de>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAM61GWsC/yXMTQqAIBBA4avErBPMTKirRAvTqSboB80Iwrtnt
 fwW793g0RF6aLIbHJ7kaVsTijwDM+l1REY2GQQXqhC8ZmEpJVejZgsZxq2sVV9pUw0WUrI7HOj
 6dm3324d+RnO8D4jxASAF1FNwAAAA
X-Change-ID: 20261209-um3406ga-mic-0d496b5ac5fd
To: Vijendar Mukunda <Vijendar.Mukunda@amd.com>, 
 Venkata Prasad Potturu <venkataprasad.potturu@amd.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, stable@vger.kernel.org, 
 Andreas Paul <a.paul@paro-it.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796847147; l=1491;
 i=a.paul@paro-it.de; s=20261209; h=from:subject:message-id;
 bh=9HsKnWOOMhcvXN2N5kMF0orY5HLiY/elQphfcq5KGFo=;
 b=BMAuXW9XCiAjvvzIv8eZnjz9EKkD86NkMnqxImnNIxD5FRPPiej0E1h42awFEFzcfvpHi9qsR
 pQYOyMnUAfzD9Eseb6p6mLOnPsDtoee1RzhDJJk1CoKeGIRpWKvClcH
X-Developer-Key: i=a.paul@paro-it.de; a=ed25519;
 pk=KG07upv+LR2MEemqgVSnOGPWu0JR7Myy8ga0suQL5UA=
X-Endpoint-Received: by B4 Relay for a.paul@paro-it.de/20261209 with auth_id=1815
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The internal PDM microphone of the ASUS Zenbook 14 UM3406GA (ACP 7.2)
is not detected. Two values in the BIOS (version 305) get in the way:

- acp-audio-config-flag is 0x10, so snd_acp_pci takes the ACP instead
  of snd_pci_ps. Patch 1 adds the model to
  acp70_acpi_flag_override_table, as already done for the Zenbook S14
  and S16.

- _WOV returns a constant 0, so snd_pci_ps does not create the PDM
  device. Patch 2 adds a DMI table of models on which _WOV is ignored.

Both patches are needed. With patch 1 alone snd_pci_ps binds, but no
DMIC appears; without patch 1 snd_pci_ps is never used.

Tested on the device with both changes built as modules for a 7.3.6
kernel. The series applies to asoc/for-next without changes.

If you would rather handle the _WOV value differently, for example
with a quirk flag in struct acp63_dev_data, I am happy to rework
patch 2.

As noted in the changelogs, an AI coding assistant helped with the
root cause analysis and the changelogs.

---
Andreas Paul (2):
      ASoC: amd: acp: Add ACP70 ACPI flag override for ASUS Zenbook 14 UM3406GA
      ASoC: amd: ps: Ignore _WOV on ASUS Zenbook 14 UM3406GA

 sound/soc/amd/acp-config.c |  7 +++++++
 sound/soc/amd/ps/pci-ps.c  | 24 +++++++++++++++++++++---
 2 files changed, 28 insertions(+), 3 deletions(-)
---
base-commit: b7355a9f207f2dd88468d094a1e5318a56e96f0a
change-id: 20261209-um3406ga-mic-0d496b5ac5fd

Best regards,
--  
Andreas Paul <a.paul@paro-it.de>

