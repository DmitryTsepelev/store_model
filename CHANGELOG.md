# Change log

# 5.0.0 (eventually)

- TODO: change parent tracking default (https://github.com/DmitryTsepelev/store_model/issues/183)

## master

- [PR #260](https://github.com/DmitryTsepelev/store_model/pull/260) Read integer attributes that hold true or an array ([@DmitryTsepelev])
- [PR #259](https://github.com/DmitryTsepelev/store_model/pull/259) Raise CastError when an array or hash attribute gets a string that is not JSON ([@vikashagarwal])
- [PR #258](https://github.com/DmitryTsepelev/store_model/pull/258) Add `store_model` ActiveRecord macro for resolving a StoreModel class from a sibling column ([@JacobNWolf])

## 4.7.0 (2026-12-04)

- [PR #255](https://github.com/DmitryTsepelev/store_model/pull/255) Skip parent assignment for models declaring a parent attribute ([@HoneyryderChuck])
- [PR #254](https://github.com/DmitryTsepelev/store_model/pull/254) Add unknown attributes after declared writers run during casts ([@HoneyryderChuck])
- [PR #251](https://github.com/DmitryTsepelev/store_model/pull/251) Assign parents to models written through store_attribute accessors ([@HoneyryderChuck])
- [PR #252](https://github.com/DmitryTsepelev/store_model/pull/252) Pass as_json options to models nested in arrays of non-models ([@HoneyryderChuck])
- [PR #250](https://github.com/DmitryTsepelev/store_model/pull/250) Preserve stored keys matching framework writers during casts ([@imacomber])
- [PR #241](https://github.com/DmitryTsepelev/store_model/pull/241) Preserve unknown attributes when updating nested models in place ([@imacomber])
- [PR #247](https://github.com/DmitryTsepelev/store_model/pull/247) Handle nil elements in array and hash validation ([@JacobNWolf])

## 4.6.2 (2026-11-07)

- [PR #240](https://github.com/DmitryTsepelev/store_model/pull/240) Avoid repeated casts when stored models have unknown attributes ([@imacomber])
- [PR #237](https://github.com/DmitryTsepelev/store_model/pull/237) Preserve the payload's key type when recovering from an unknown attribute ([@ClayShentrup])
- [PR #235](https://github.com/DmitryTsepelev/store_model/pull/235) fix: pass `#as_json` options downstream to nested attributes ([@HoneyryderChuck])
- [PR #238](https://github.com/DmitryTsepelev/store_model/pull/238) simplifying parent assignment ([@HoneyryderChuck])


## 4.6.1 (2026-08-02)

- [PR #233](https://github.com/DmitryTsepelev/store_model/pull/233) fix: support raw hash serialization ([@HoneyryderChuck])
- [PR #231](https://github.com/DmitryTsepelev/store_model/pull/231) fix: support decoding a null JSON value ([@HoneyryderChuck])

## 4.6.0 (2026-05-10)

- [PR #226](https://github.com/DmitryTsepelev/store_model/pull/226) Handle frozen StoreModel instances gracefully ([@segiddins])
- [PR #229](https://github.com/DmitryTsepelev/store_model/pull/229) Skip parent assignment in _read_attribute for non-StoreModel values ([@ryanbuzzanca])
- [PR #228](https://github.com/DmitryTsepelev/store_model/pull/228) Add configuration for setting accepts_nested_attributes_for update only behavior ([@danielvdao])
- [PR #225](https://github.com/DmitryTsepelev/store_model/pull/225) Fix union type introspection ([@DmitryTsepelev])

## 4.5.0 (2026-02-07)

- [PR #223](https://github.com/DmitryTsepelev/store_model/pull/223) Add before and after validation hooks ([@killondark])
- [PR #224](https://github.com/DmitryTsepelev/store_model/pull/224) Support ActiveAdmin usecases ([@dtaniwaki])

## 4.4.0 (2025-12-13 🎄)

- [PR #218](https://github.com/DmitryTsepelev/store_model/pull/218) Handle hash types on parent assignment ([@MatheusRich])
- [PR #219](https://github.com/DmitryTsepelev/store_model/pull/219) Add nested errors object as error's options/details ([@zverok])
- [PR #220](https://github.com/DmitryTsepelev/store_model/pull/220) Support ActiveModel 8.1+ normalization API ([@ixti])

## 4.3.0 (2025-07-26)

- [PR #214](https://github.com/DmitryTsepelev/store_model/pull/214) Union types: Convenience layer over OneOf ([@mikebaldry])
- [PR #213](https://github.com/DmitryTsepelev/store_model/pull/213) Add hash type support for storing keyed collections of StoreModel objects ([@mikebaldry])
- [PR #212](https://github.com/DmitryTsepelev/store_model/pull/212) Skip missing attributes ([@dmitrytrager])

## 4.2.2 (2025-06-07)

- [PR #208](https://github.com/DmitryTsepelev/store_model/pull/208) Allow OnePolymorphic member models to handle missing attrs ([@bengladwell])

## 4.2.1 (2025-02-01)

- [PR #200](https://github.com/DmitryTsepelev/store_model/pull/200) Don't use #to_h on store model instances in OnePolymorphic types ([@23tux])

## 4.2.0 (2024-12-08)

- [PR #192](https://github.com/DmitryTsepelev/store_model/pull/192) Add convenience methods to instantiate model from type ([@bengladwell])
- [PR #194](https://github.com/DmitryTsepelev/store_model/pull/194) Fix accepts_nested_attributes_for triggering db connection in rails 7.2 ([@balbesina])
- [PR #196](https://github.com/DmitryTsepelev/store_model/pull/196) Fix for AR association accepts_nested_attributes_for and a raise_if proc ([@evaniainbrooks])

## 4.1.0 (2024-10-05)

- [PR #186](https://github.com/DmitryTsepelev/store_model/pull/186) Allow using floats as enum values ([@zabil-maooz])

## 4.0.0 (2024-09-06)

- [PR #182](https://github.com/DmitryTsepelev/store_model/pull/182) Update Ruby and Rails versions, raise an error when database is not available (cause private API we use is deprecated https://github.com/rails/rails/commit/e0a55b038f7f2f50d1467876558be183be6cedaa) ([@DmitryTsepelev])
- [PR #181](https://github.com/DmitryTsepelev/store_model/pull/181) Treat all Hash-like input as a Hash ([@ql])
- [PR #180](https://github.com/DmitryTsepelev/store_model/pull/180) Add update_only option to StoreModel#accepts_nested_attributes_for ([@ql])

## 3.0.2 (2024-06-05)

- [PR #176](https://github.com/DmitryTsepelev/store_model/pull/176) fix: serialize empty has-many array ([@bf4])

## 3.0.1 (2024-06-04)

- [PR #173](https://github.com/DmitryTsepelev/store_model/pull/173) Fixed issue for empty nested array ([@manuelvanrijn])

## 3.0.0 (2024-06-01)

- Make `StoreModel.config.serialize_enums_using_as_json = true` default
- [PR #171](https://github.com/DmitryTsepelev/store_model/pull/171) Fix issue with serialization options not applied to nested objects ([@osanay])
- [PR #169](https://github.com/DmitryTsepelev/store_model/pull/169) Restore behavior to always store unknown attributes in the database ([@osanay])

## 2.4.0 (2024-03-15)

- [PR #168](https://github.com/DmitryTsepelev/store_model/pull/168) Optional parent tracking ([@paneq])

## 2.3.0 (2024-03-02)

- [PR #164](https://github.com/DmitryTsepelev/store_model/pull/164) Manageable raising on invalid enum value ([@alexeevit])

## 2.2.0 (2024-01-06 🎄)

- [PR #162](https://github.com/DmitryTsepelev/store_model/pull/162) Improve inspect readability ([@neilvcarvalho])
- [PR #161](https://github.com/DmitryTsepelev/store_model/pull/161) Addresses error deserializing malformed json string ([@agiveygives])
- [PR #163](https://github.com/DmitryTsepelev/store_model/pull/163) Fix accepts_nested_attributes_for with allow_destroy: true raising error when database is not initialized or table for model doesnt exist ([@dush])

## 2.1.2 (2023-10-07)

- [PR #156](https://github.com/DmitryTsepelev/store_model/pull/156) Override of accepts_nested_attributes_for breaks app start when connection to db is not available ([@Supernich])

## 2.1.1 (2023-08-29)

- [PR #154](https://github.com/DmitryTsepelev/store_model/pull/154) Fix serialization on nested objects ([@mweitzel])

## 2.1.0 (2023-06-31)

- [PR #152](https://github.com/DmitryTsepelev/store_model/pull/152) Use accepts_nested_attributes_for with StoreModel::NestedAttributes   ([@morgangrubb])
- [PR #153](https://github.com/DmitryTsepelev/store_model/pull/153) Model#as_json serializes key-value enums using keys  ([@DmitryTsepelev])

## 2.0.1 (2023-05-09)

- [PR #148](https://github.com/DmitryTsepelev/store_model/pull/148) Fix defaults issue ([@RudskikhIvan])

## 2.0.0 (2023-05-06)

- [PR #146](https://github.com/DmitryTsepelev/store_model/pull/146) Serializing and deserializing values during save. Fixes lockbox but changes the way dates are stored (this might be a breaking change) ([@RudskikhIvan])

## 1.6.2 (2023-03-17)

- [PR #143](https://github.com/DmitryTsepelev/store_model/pull/143) Propogate validation context to store model ([@penguoir])

## 1.6.1 (2023-03-10)

- [PR #136](https://github.com/DmitryTsepelev/store_model/pull/136) Remove enum mapping instance method ([@jas14])

## 1.6.0 (2023-02-19)

- [PR #135](https://github.com/DmitryTsepelev/store_model/pull/135) Create class enum accessor ([@jas14])

## 1.5.1 (2023-01-21)

- [PR #139](https://github.com/DmitryTsepelev/store_model/pull/139) Add _destroy attr_accessor for association in nested attributes ([@mateusnava])

## 1.5.0 (2023-01-17)

- [PR #138](https://github.com/DmitryTsepelev/store_model/pull/138) Support option `allow_destroy` to accepts_nested_attributes_for ([@mateusnava])

## 1.3.0 (2022-10-21)

- [PR #128](https://github.com/DmitryTsepelev/store_model/pull/128) Fix fetch to handle `nil` values ([@danielvdao])

## 1.2.0 (2022-08-18)

- [PR #126](https://github.com/DmitryTsepelev/store_model/pull/126) Add access to attributes using brackets ([@raphox])

## 1.1.0 (2022-07-31)

- [PR #125](https://github.com/DmitryTsepelev/store_model/pull/125) Add config option serialize_unknown_attributes ([@Flixt])
- [PR #124](https://github.com/DmitryTsepelev/store_model/pull/124) Alias :== as :eql? ([@jdeff])

## 1.0.0 (2022-06-27)

- [PR #117](https://github.com/DmitryTsepelev/store_model/pull/117) Rails 7 support ([@DmitryTsepelev])
- [PR #112](https://github.com/DmitryTsepelev/store_model/pull/111) Fix validation for cast attributes ([@zk475811])

## 0.13.0 (2022-02-11)

- [PR #112](https://github.com/DmitryTsepelev/store_model/pull/112) Deprecate ruby 2.5 ([@DmitryTsepelev])
- [PR #108](https://github.com/DmitryTsepelev/store_model/pull/108) Fix saving unknown_attributes ([@nikokon])

## 0.12.0 (2021-10-03)

- [PR #102](https://github.com/DmitryTsepelev/store_model/pull/102) Add support for enum affixes ([@CodeMogul])

## 0.11.1 (2021-09-09)

- [PR #99](https://github.com/DmitryTsepelev/store_model/pull/99) Don't load railtie if there is no rails ([@mherold])

## 0.11.0 (2021-09-08)

- [PR #99](https://github.com/DmitryTsepelev/store_model/pull/99) Add `#hash` method ([@skryukov])

## 0.10.0 (2021-07-06)

- [PR #97](https://github.com/DmitryTsepelev/store_model/pull/97) Add predicate methods ([@f-mer])

## 0.9.0 (2021-04-21)

- [PR #93](https://github.com/DmitryTsepelev/store_model/pull/93) Handle aliases with has_attributes ([@Zooip])

## 0.8.2 (2021-02-10)

- [PR #88](https://github.com/DmitryTsepelev/store_model/pull/88) Avoid overriding parent validation messages when child is invalid ([@DmitryTsepelev])

## 0.8.1 (2021-01-25)

- [PR #79](https://github.com/DmitryTsepelev/store_model/pull/79) Fix infinite loop with nested model and :attributes key ([@timhwang21]())

## 0.8.0 (2020-06-12)

- Rename type classes to One/Many ([@DmitryTsepelev][])
- [PR #61](https://github.com/DmitryTsepelev/store_model/pull/61) Add polymorfic associations ([@HolyWalley]())

## 0.7.0 (2019-11-19)

- [PR #48](https://github.com/DmitryTsepelev/store_model/pull/46) Support merging errors for ArrayType ([@bostanio]())

## 0.6.2 (2019-11-17)

- [PR #46](https://github.com/DmitryTsepelev/store_model/pull/46) Validate all elements of ArrayType ([@bostanio]())

## 0.6.1 (2019-10-14)

- [PR #42](https://github.com/DmitryTsepelev/store_model/pull/42) Depend on activerecord only in the gemspec ([@keithpitt]())
- [PR #38](https://github.com/DmitryTsepelev/store_model/pull/38) Fix inspect output for false values ([@zokioki]())

## 0.6.0 (2019-09-19)

- [PR #35](https://github.com/DmitryTsepelev/store_model/pull/35) Maintain `#parent` reference for StoreModels ([@blaze182][])

## 0.5.3 (2019-09-05)

- [PR #34](https://github.com/DmitryTsepelev/store_model/pull/34) Fix `#unknown_attributes` assignment for `ArrayType` ([@iarie][])

## 0.5.2 (2019-08-23)

- [PR #29](https://github.com/DmitryTsepelev/store_model/pull/29) Properly compare enum attributes in `Model#==` ([@DmitryTsepelev][])
- [PR #26](https://github.com/DmitryTsepelev/store_model/pull/26) Add YARD docs ([@DmitryTsepelev][])

## 0.5.1 (2019-08-06)

- [PR #25](https://github.com/DmitryTsepelev/store_model/pull/25) Add `#has_attribute?` method to keep `simple_form` compatibility ([@DmitryTsepelev][])

## 0.5.0 (2019-08-05)

- [PR #22](https://github.com/DmitryTsepelev/store_model/pull/22) Store unknown attributes in `#unknown_attributes` ([@DmitryTsepelev][])

## 0.4.1 (2019-07-31)

- [PR #21](https://github.com/DmitryTsepelev/store_model/pull/21) Properly validate and handle nested models ([@DmitryTsepelev][])

## 0.4.0 (2019-07-26)

- [PR #17](https://github.com/DmitryTsepelev/store_model/pull/17) Update nested store models with `#accepts_nested_attributes_for` ([@DmitryTsepelev][])
- [PR #16](https://github.com/DmitryTsepelev/store_model/pull/16) Add support for enums ([@DmitryTsepelev][])

## 0.3.2 (2019-06-13)

- [PR #12](https://github.com/DmitryTsepelev/store_model/pull/12) Fixes [Issue #11](https://github.com/DmitryTsepelev/store_model/pull/11) ([@DmitryTsepelev][])

## 0.3.1 (2019-06-13)

- [PR #10](https://github.com/DmitryTsepelev/store_model/pull/10) Fixes [Issue #9](https://github.com/DmitryTsepelev/store_model/pull/9) ([@DmitryTsepelev][])

## 0.3.0 (2019-05-06)

- [PR #6](https://github.com/DmitryTsepelev/store_model/pull/6) Rewrite MergeErrorStrategy to work with Rails 6.1 ([@DmitryTsepelev][])

## 0.2.0 (2019-04-30)

- [PR #5](https://github.com/DmitryTsepelev/store_model/pull/5) Raise error when `#cast` cannot handle the passed instance ([@DmitryTsepelev][])
- [PR #5](https://github.com/DmitryTsepelev/store_model/pull/5) Add array type generation via Model#to_array_type ([@DmitryTsepelev][])

## 0.1.2 (2019-03-14)

- `:store_model` validation should not allow nil by default

## 0.1.1 (2019-02-21)

- Fix crash in presence validator ([@DmitryTsepelev][])

## 0.1.0 (2019-02-20)

- Initial version ([@DmitryTsepelev][])

[@DmitryTsepelev]: https://github.com/DmitryTsepelev
[@iarie]: https://github.com/iarie
[@blaze182]: https://github.com/blaze182
[@zokioki]: https://github.com/zokioki
[@keithpitt]: https://github.com/keithpitt
[@bostanio]: https://github.com/bostanio
[@timhwang21]: https://github.com/timhwang21
[@Zooip]: https://github.com/Zooip
[@f-mer]: https://github.com/f-mer
[@skryukov]: https://github.com/skryukov
[@mherold]: https://github.com/mherold
[@CodeMogul]: https://github.com/CodeMogul
[@nikokon]: https://github.com/nikokon
[@zk475811]: https://github.com/zk475811
[@jdeff]: https://github.com/jdeff
[@Flixt]: https://github.com/Flixt
[@raphox]: https://github.com/raphox
[@danielvdao]: https://github.com/danielvdao
[@mateusnava]: https://github.com/mateusnava
[@jas14]: https://github.com/jas14
[@penguoir]: https://github.com/penguoir
[@RudskikhIvan]: https://github.com/RudskikhIvan
[@morgangrubb]: https://github.com/morgangrubb
[@mweitzel]: https://github.com/mweitzel
[@Supernich]: https://github.com/Supernich
[@agiveygives]: https://github.com/agiveygives
[@neilvcarvalho]: https://github.com/neilvcarvalho
[@dush]: https://github.com/dush
[@alexeevit]: https://github.com/alexeevit
[@paneq]: https://github.com/paneq
[@osanay]: https://github.com/osanay
[@manuelvanrijn]: https://github.com/manuelvanrijn
[@bf4]: https://github.com/bf4
[@ql]: https://github.com/ql
[@zabil-maooz]: https://github.com/zabil-maooz
[@bengladwell]: https://github.com/bengladwell
[@balbesina]: https://github.com/balbesina
[@evaniainbrooks]: https://github.com/evaniainbrooks
[@23tux]: https://github.com/23tux
[@mikebaldry]: https://github.com/mikebaldry
[@dmitrytrager]: https://github.com/dmitrytrager
[@MatheusRich]: https://github.com/MatheusRich
[@zverok]: https://github.com/zverok
[@ixti]: https://github.com/ixti
[@killondark]: https://github.com/killondark
[@dtaniwaki]: https://github.com/dtaniwaki
[@ryanbuzzanca]: https://github.com/ryanbuzzanca
[@segiddins]: https://github.com/segiddins
[@HoneyryderChuck]: https://github.com/HoneyryderChuck
[@ClayShentrup]: https://github.com/ClayShentrup
[@imacomber]: https://github.com/imacomber
[@JacobNWolf]: https://github.com/JacobNWolf
[@vikashagarwal]: https://github.com/vikashagarwal
