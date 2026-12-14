From: Weidong Wang <weidongw@illinois.edu>
Subject: [PATCH v2 0/2] iio: temperature: mlx9063x: Reject zero emissivity
Date: Sun, 13 Dec 2026 18:19:59 -0600
Message-Id: <20261213-kbug-l2491-v2-0-2f19634095d2@illinois.edu>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAC82H2sC/22NwQ6CMBBEf4Xs2ZruSlQ8+R+GAy0rrBJqWiAa0
 n+3xauZ00tm3qwQ2AsHuBQreF4kiBsT0K4A2zdjx0raxECajkh4UE8zd2qgskJFrA2WzUlbrCA
 NXp7v8t5kt/rHYTYPtlM25EYvYXL+s70tmHt/xQuqlJLYsjkbw3iVYZDRSdhzO0MdY/wCcbsBK
 LkAAAA=
X-Change-ID: 20261213-kbug-l2491-2e0b14a70c19
To: Jonathan Cameron <jic23@kernel.org>
Cc: Crt Mori <cmo@melexis.com>, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, linux-iio@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797207599; l=1361;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=eZV6DNt5ZHqFp4zhp5r9F4WJrSVamX/osDSlE5BCp2U=;
 b=DEl94b5EeKSh4mhfrGN/27+y7SrVXPJi7rH56MhmTyQNuRMIMiGfmf6QdlLfeAEQH5+QDjxTH
 Lgp/MAMR0/mDLwD4Bj7AmjEt1YF1uaq9gmxNQ8nL5cQhbdHOmU8vbuU
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mlx90632 and mlx90635 accept emissivity values below 0.001, which are
stored as 0, and the next object temperature read then divides by a
value proportional to the emissivity. Patch 1 fixes mlx90632, patch 2
the same check in mlx90635.

Changes in v2:
- Reword the code comment (Jonathan)
- Add the mlx90635 fix as patch 2 instead of a separate patch (Jonathan)
- v1 of patch 2: https://lore.kernel.org/all/20261213-kbug-l2491b-v1-1-648cc6fcc0c0@illinois.edu/
- v1: https://lore.kernel.org/all/20261213-kbug-l2491-v1-1-142eceb8bbe1@illinois.edu/

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/iio/temperature/mlx90632.o drivers/iio/temperature/mlx90635.o;
  no new warnings.
- checkpatch.pl --strict: no errors or warnings.

---
Weidong Wang (2):
      iio: temperature: mlx90632: Reject zero emissivity
      iio: temperature: mlx90635: Reject zero emissivity

 drivers/iio/temperature/mlx90632.c | 4 ++--
 drivers/iio/temperature/mlx90635.c | 4 ++--
 2 files changed, 4 insertions(+), 4 deletions(-)
---
base-commit: 440601bacbd62b066707d2ed517be311be9874d0
change-id: 20261213-kbug-l2491-2e0b14a70c19

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

