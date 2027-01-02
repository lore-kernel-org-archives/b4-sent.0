From: Joseph Morse <still_@mailum.com>
Subject: [PATCH v2 0/2] EDITME: cover title for cat5-gup-longterm-L1
Date: Sat, 02 Jan 2027 07:04:35 -0500
Message-Id: <20270102-cat5-gup-longterm-l1-v2-0-6ad494545f7c@mailum.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIANPnOGsC/4WNQQ6CMBBFr0Jm7Zh2kiq48h6GRVtHmIRS0gLRE
 O5u5QIu30v++xtkTsIZbtUGiVfJEscCdKrA93bsGOVZGEjRVWlF6O1ssFsmHOLYzZwCDho11d4
 Y4xvnCMp0SvyS95F9tIV7yXNMn+Nl1T/7J7iWJjZWW2LXXNjW92BlWMLZxwDtvu9fcrUhdbkAA
 AA=
X-Change-ID: 20270102-cat5-gup-longterm-l1-128c555c9bb2
To: David Hildenbrand <david@kernel.org>, 
 John Hubbard <jhubbard@nvidia.com>, 
 Andrew Morton <akpm@linux-foundation.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-mm@kvack.org, linux-kselftest@vger.kernel.org, 
 Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798891541; l=730;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=y4gK/x1ljWD3GravdxgVWpTiIAHCcAUpmN0A+f22qPA=;
 b=WwBI26Vt6sG9hm5xKqlCHPZPwXieaBKPWVo8ZwqqWsNT3YNvIWKnStM4T1DV3vZE7rrVfao3+
 /sQC+h6ZY6NDVxwkK1D+EdCPis96AS6Ox4BD+lcKd6kYZ7NvC9/1iNg
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Signed-off-by: Joseph Morse <still_@mailum.com>
---
Changes in v2:
- EDITME: describe what is new in this series revision.
- EDITME: use bulletpoints and terse descriptions.
- Link to v1: https://lore.kernel.org/r/20270102-cat5-gup-longterm-l1-v1-1-9a1a2eb96ea8@mailum.com

---
Joseph Morse (2):
      selftests/mm: gup_longterm: unmap VMA on unknown fs in io_uring test
      selftests/mm: gup_longterm: skip unlink() when mkstemp() fails

 tools/testing/selftests/mm/gup_longterm.c | 7 +++----
 1 file changed, 3 insertions(+), 4 deletions(-)
---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270102-cat5-gup-longterm-l1-128c555c9bb2

Abra cadabra,
-- 
Joseph Morse <still_@mailum.com>

