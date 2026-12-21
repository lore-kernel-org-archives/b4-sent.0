From: Weidong Wang <weidongw@illinois.edu>
Subject: [PATCH v3 0/2] iio: temperature: mlx9063x: Reject zero emissivity
Date: Mon, 21 Dec 2026 16:42:48 -0600
Message-Id: <20261221-kbug-l2491-v3-0-b059ea89621c@illinois.edu>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAGirKWsC/3WNQQ6CMBBFr0K6tqYzVBRX3sO4oGWEUQKmhUZDu
 Lst7oxmVi/5780sPDkmL47ZLBwF9jz0EfJNJmxb9Q1JriMLVFgAQi7vZmpkh7oEiaQM6GqvLJQ
 iCg9HV36usfPlw34yN7JjKqRFy34c3Gv9FiDtfoYDyHgayZI5GENw4q7jfmC/pXoSqR3wv41SS
 bxCWeRalbsav+xlWd6rK+US9wAAAA==
X-Change-ID: 20261213-kbug-l2491-2e0b14a70c19
To: Jonathan Cameron <jic23@kernel.org>
Cc: Crt Mori <cmo@melexis.com>, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, linux-iio@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797892968; l=1466;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=ZCJBoLcBvAjFPLR4RyCrheznkSf2iYOj1w3EModywnc=;
 b=oSGSCJ/yLm0lgAxH381ZLN2DeipNL/Zs2bcUajHNrlpJU3gSZP75mznd0N+9cZhJs91COt8+1
 gQrDw7cwMeoBxCyeXRhsKvXS5/BQlQeIW9sjfNdaaMrA7VzKUN3WMgX
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mlx90632 and mlx90635 accept emissivity values below 0.001, which are
stored as 0, and the next object temperature read then divides by a
value proportional to the emissivity. Patch 1 fixes mlx90632, patch 2
the same check in mlx90635.

Found by a static analysis tool.

Changes in v3:
- Move "Found by" to the cover letter (Andy)
- Split the check and return -ERANGE when out of range (Andy)
- Update the @emissivity kernel-doc range
- Add Crt's Acked-by
- v1: https://lore.kernel.org/all/20261213-kbug-l2491-v1-1-142eceb8bbe1@illinois.edu/
- v2: https://lore.kernel.org/all/20261213-kbug-l2491-v2-0-2f19634095d2@illinois.edu/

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

 drivers/iio/temperature/mlx90632.c | 12 ++++++++----
 drivers/iio/temperature/mlx90635.c | 12 ++++++++----
 2 files changed, 16 insertions(+), 8 deletions(-)
---
base-commit: 440601bacbd62b066707d2ed517be311be9874d0
change-id: 20261213-kbug-l2491-2e0b14a70c19

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

