# Lab 12 — Fetch, Remember, Store (People Book)

**Student:** Ilnur Fanisovich · **Partner:** TODO

---

## Part 1 — questions

**Run `peek.dart` twice. Are the three people the same? Remove `seed` and run it twice more. What changed, and why does a seed matter for paging and for tests?**
With `seed=lab12` both runs printed the same three people: *Douglas*, *Ibralina*, *ایلیا*. `info` was the same too: `{seed: lab12, results: 3, page: 1, version: 1.4}`. Without `seed`, every run gave three different people (*Maja, حامد, Clyde*, then *Shivansh, آدرینا, Natalie*). The server also picked a new random seed each time (`e35a7bc40b5a5649`, `49f25fae7748991d`) and sent it back in `info.seed`. The seed fixes the random generator. Same seed + same page → same people. That is what makes paging work: page 2 of `lab12` is always the same "next part" of page 1 (I checked: `page=2` gave *Brice, Iida, Giulia* twice). Without a seed, "page 2" is just another random set that can repeat or skip people. For tests, a seed means a saved response (the fixture) still matches what the real API returns. Expected values such as names and uuids stay stable.

**In `people.json`, find an object nested two levels deep, a number that is sent as a string, and a value you could use as a unique id for a person.**
- Two levels deep: `results[i].location.street` (`{number, name}`), `location.coordinates` and `location.timezone`. Each one is an object inside `location`, which is inside the person.
- A number sent as a string: `location.coordinates.latitude` / `longitude`, e.g. `"87.3217"` and `"-113.9607"`. `timezone.offset` (`"+10:00"`) and `info.version` (`"1.4"`) are strings too.
- Unique id: `login.uuid`, e.g. `42f5dc11-3943-49d6-8f79-581949b5c22f`. `id.value` is not usable: it is a national ID, and for the third person (nat `IR`) it is `null` with an empty `id.name`.

**Request `results=20` with `nat=us,gb,nl` and print the `runtimeType` of every `postcode`. Which types do you see?**
Both `int` and `String`. With `seed=lab12`: US → `int` (5 people, e.g. `34228`), GB → `String` (11, e.g. `"FX0 8YS"`), NL → `String` (4, e.g. `"7265 FM"`, because Dutch postcodes contain letters). An unseeded run looked the same: US always `int`, GB and NL always `String`. So `postcode` has to be read with `.toString()`. Both `as int` and `as String` crash on one of the countries.

*Side finding:* `inc` takes part in the seeded generation too. `seed=lab12&inc=name,login` gave *Douglas, Antonino, Wilma* instead of *Douglas, Ibralina, ایلیا* (same uuids, different names). With the app's full `inc` list the people are the same as without `inc`. Still, the app must always send the same `inc`, or a saved seed would give different people.

**Add `gender=female` to the seeded request. Is the filter respected together with a seed? Record what you saw.**
No. `?results=3&seed=lab12&gender=female` returned exactly the same people as without the filter: *Douglas (male), Ibralina (female), ایلیا (male)*. With `results=10` I got 4 males and 6 females. Without a seed, `gender=female` returned 10 out of 10 females. The seed wins, and `gender` is ignored when a seed is present. (`nat` *is* respected together with a seed. The seeded `nat=us,gb,nl` request above only returned US/GB/NL.) That is why the app filters by nationality but has no gender setting.

**Look at `info`. There is no `total`. What does that mean for a Load more button?**
The API never says how many people exist or when the list ends. Random User can generate people for any seed and page, so there is no last page. A Load more button cannot be disabled by `page * results >= total`. It stays available and simply asks for `page + 1` with the same seed. The UI shows how many people are loaded ("Load more (40 shown)") instead of "40 of N". The state has to keep the seed and the page number itself, because the server does not keep any cursor for us.

## Part 2 — questions

**`coordinates.latitude` arrives as `"-69.8246"`. What happens with `as double`? What is the right call?**
`as double` is a cast, not a conversion. The value is a `String`, so it throws at runtime: `type 'String' is not a subtype of type 'double' in type cast`. Every person fails to parse. The right call is `double.parse(value)` (or `double.tryParse` when a fallback is wanted). `Person._toDouble` accepts both a `num` and a `String`, so the model also survives if the API ever sends a real number. A string that is not a number throws `FormatException`, and `PeopleApi` turns that into an `ApiException`.

**The response also contains `login.password` and its hashes. Your model ignores them. Why is ignoring every key you do not need the right default?**
- *Safety:* whatever the model holds can end up in the SQLite file, logs or crash reports. A password and its md5/sha hashes must never be stored on the phone, even fake ones.
- *Robustness:* every key you read is a key that can break you when it is renamed, becomes `null` or changes type (like `postcode`). Keys you never read cannot crash `fromJson`, and new keys the API adds later are ignored automatically.
- *Simplicity:* the flat `Person` maps 1:1 onto a table row. Unused fields would be extra columns, extra migrations and extra memory for nothing.

The same idea applies on the wire: `inc=name,location,email,login,dob,phone,id,picture,nat` asks the server not to send `registered`, `cell` and `gender` at all. `login` is included only because the uuid lives there.

**T6 — failures → `ApiException`** (`lib/data/people_api.dart`): timeout after 10 s → "The server took too long to answer…"; `http.ClientException` (no network, DNS failure) → "Could not reach the server…"; status ≠ 200 → "The server answered 503…"; `FormatException` from `jsonDecode` → "The server sent something that is not valid data."; an `error` key → "The service is having trouble: down"; a body that decodes but has the wrong shape (`TypeError`/`FormatException` inside `fromJson`) → "…a shape this app cannot read."

## Part 3 — questions

**Retry keeps the seed and pull to refresh changes it. Why is that the right behaviour for each?**
Retry answers "that request failed, please do it again". The user expects the list they were looking at (or about to see) to come back, so it must be the same seed. Otherwise a flaky connection would quietly replace people they had already scrolled past, and any page they had loaded would no longer match. `PeopleError` carries the seed that failed for exactly this reason. Pull to refresh answers "show me something new". Same seed + page 1 would return the same 20 people, so refresh would look broken. A new seed (`DateTime.now().millisecondsSinceEpoch`) gives a new random set and resets paging to page 1 of that seed.

**Lab 11 needed a second request for details and this lab does not. What in the two APIs explains the difference?**
DummyJSON (Lab 11) is a store of records with numeric ids and an endpoint per record (`/users/{id}`). The list could be trimmed to a few fields and the full record fetched on demand. randomuser.me stores nothing. People are generated from seed + page, there is no "get one person by id" endpoint, and every list item already is the complete person (name, location, coordinates, dob, picture, ...). So the details screen just receives the `Person` object from the list. A second request would not even be possible: asking again means regenerating the whole page.
