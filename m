From: Thomas Roos <thomas@roosesweb.de>
Subject: [meta-python][PATCH 00/12] Recipes for Home Assistant 2026.12
Date: Tue, 22 Dec 2026 17:54:29 +0100
Message-Id: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/03MQQrCMBBG4asM/7oDdmoTyFVKFzWONoJJSaJYS
 u8u6sblW7xvQ9EctMDRhqzPUEKKcNQ2BD9P8aocznAEOYhpRYRr4rvWiZe1zilybzsxYntr/BE
 NYcl6Ca8vOIy/Lo/TTX39KMPfOmLf38L2oZ5/AAAA
X-Change-ID: 20261222-to-meta-python-5732627576c4
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797958469; l=2892;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=im+wgAe9MO91seQqsB6ELoNFdDkVFo4jpucMNESIsxk=;
 b=ySKKN2rwcgt7rwT+sMKNxmpx2IIku6486kmzzDW52GQOS3GVPiR55wEhptzrunfb4fifpSpym
 SqkM2E5QxdYApSXLRNoKP3FeDSRlDkg9NixMc4TZrEqPM3ERByGLWLf
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These recipes are needed for Home Assistant 2026.12.3 in meta-homeassistant
(https://github.com/meta-homeassistant/meta-homeassistant/pull/217), but they
are not specific to it.

- tinycss2 imports webencodings, but did not depend on it.
- pycryptodomex was dropped from openembedded-core with pycryptodome 4. Several
  packages, for example reolink-aio, still import the Cryptodome namespace. The
  3.x branch still gets security fixes.
- meteorjson is a fork of orjson, which several packages switched to.
  meteorjson-orjson provides the orjson module on top of it.
- sqlalchemy 2.1 needs a small patch until openembedded-core has Cython 3.3.
- pillow gets WebP support.
- The other recipes are new dependencies.

Tested on qemux86-64: the Home Assistant ptests pass with these recipes, and so
do the ptests of aiortsp, pyrate-limiter and meteorjson. All but asyncpg and
the pillow change also run on a Raspberry Pi 4.

Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
Thomas Roos (12):
      python3-tinycss2: add missing runtime dependency
      python3-pycryptodomex: add recipe
      python3-meteorjson: add recipe
      python3-meteorjson-orjson: add recipe
      python3-sqlalchemy: upgrade 2.0.54 -> 2.1.10
      python3-dpkt: add recipe
      python3-aiortsp: add recipe
      python3-pyrate-limiter: add recipe
      python3-pyzipper: add recipe
      python3-striprtf: add recipe
      python3-pillow: enable WebP support
      python3-asyncpg: add recipe

 .../include/ptest-packagelists-meta-python.inc     |   3 +
 .../python/python3-aiortsp_1.4.0.bb                |  19 +++
 .../python/python3-asyncpg_0.32.0.bb               |  18 +++
 .../recipes-devtools/python/python3-dpkt_1.9.8.bb  |  14 ++
 .../python/python3-meteorjson-crates.inc           |  62 ++++++++
 .../python/python3-meteorjson-orjson_0.1.0.bb      |  17 +++
 ...1-Guard-avx512-module-with-x86-target-cfg.patch |  37 +++++
 ...eature-detection-macro-in-pystrref-object.patch |  34 +++++
 ...ep-loads-in-a-64-KiB-worker-thread-after-.patch | 159 +++++++++++++++++++++
 .../python/python3-meteorjson_3.13.0.bb            |  58 ++++++++
 .../python/python3-pillow_13.0.0.bb                |   4 +-
 .../python/python3-pycryptodomex_3.24.2.bb         |  32 +++++
 .../python/python3-pyrate-limiter_4.5.1.bb         |  34 +++++
 .../python/python3-pyzipper_0.3.6.bb               |  14 ++
 .../0001-pyproject.toml-accept-Cython-3.2.patch    |  32 +++++
 ...hemy_2.0.54.bb => python3-sqlalchemy_2.1.10.bb} |   6 +-
 .../python/python3-striprtf_0.0.29.bb              |  11 ++
 .../python/python3-tinycss2_1.5.1.bb               |   2 +
 18 files changed, 553 insertions(+), 3 deletions(-)
---
base-commit: 27c62307166e9d74a45f23c1191cc5757fccee18
change-id: 20261222-to-meta-python-5732627576c4

Best regards,
--  
Thomas Roos <thomas@roosesweb.de>

