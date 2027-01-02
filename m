From: Emir Faruk Topal <topalemirfaruk1@gmail.com>
Subject: [PATCH RESEND 0/2] insert-sys-cert: fix certificate comparison and
 System.map lookup
Date: Sat, 02 Jan 2027 11:47:28 +0300
Message-Id: <20270102-insert-sys-cert-fixes-v1-0-3b2a340ace84@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAKC5OGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDI3MDQwMj3cw8oI4S3eLKYt1kECMtsyK1WNfYwtwyNcnYKNUkzVAJqLegKBU
 sAdQarRTkGuzq56IUCxEvLk3KSk0uARmqVFsLAFypfAiBAAAA
X-Change-ID: 20270102-insert-sys-cert-fixes-3879eb32e4f1
To: jarkko@kernel.org, zohar@linux.ibm.com, dhowells@redhat.com
Cc: linux-kernel@vger.kernel.org, keyrings@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798879648; l=853;
 i=topalemirfaruk1@gmail.com; s=20270102; h=from:subject:message-id;
 bh=rZ3IM5d0WE3U4s82Q7I309FHRoTF0qKcxB4Igdj7npk=;
 b=RGX6fccQz4HOeDIh/Dn9SbFa3CIochoyh4Y1DIrsNgsEZ2K3Tp/rZ+gVMyAssCkohv4pOiq75
 8nOELxT4d6ICag82Pn/YtJrKMfbhyjR60GcfE0Fruyc+L/O/1Xnw9/X
X-Developer-Key: i=topalemirfaruk1@gmail.com; a=ed25519;
 pk=sJyGqxY2+7IhwfepHMbk+wkQRiIqWUk3jbsPfB4XWlc=
X-Endpoint-Received: by B4 Relay for topalemirfaruk1@gmail.com/20270102 with auth_id=2091
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes for scripts/insert-sys-cert.c:

- Compare stored and new certificates with memcmp() instead of strncmp(),
  so DER data containing NUL bytes is compared in full.
- Match System.map symbol names exactly instead of with strstr(), so
  system_extra_cert is not confused with system_extra_cert_used.

Resending because the first posting was rejected by the vger lists for
containing an HTML part. No changes.

---
Emir Faruk Topal (2):
      insert-sys-cert: compare certificates with memcmp()
      insert-sys-cert: match System.map symbol names exactly

 scripts/insert-sys-cert.c | 8 +++++---
 1 file changed, 5 insertions(+), 3 deletions(-)
---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270102-insert-sys-cert-fixes-3879eb32e4f1

Best regards,
--  
Emir Faruk Topal <topalemirfaruk1@gmail.com>

