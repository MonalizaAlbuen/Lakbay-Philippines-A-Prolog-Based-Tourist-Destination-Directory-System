:- module(directory, [init_store/0, destination/8, search/4,
                      save_destination/8, save_destination/9, save_destination/10,
                      tourism_info/2, photo_file/2,
                      delete_destination/1, category/1]).
:- use_module(library(http/json)).
:- use_module(library(error)).
:- use_module(library(filesex)).
:- use_module(library(uuid)).
:- use_module(tourism_facts).
:- dynamic destination/8.
:- dynamic destination_photo/2.
:- dynamic destination_info/2.
:- dynamic store_path/1.
:- prolog_load_context(directory, Dir),
   directory_file_path(Dir, 'data/destinations.json', Path),
   assertz(store_path(Path)).

category(beach).
category(nature).
category(heritage).
category(city).
category(adventure).

% destination(Id, Name, Province, Category, DemoBudgetPHP, Description, BestTime, Tips).
seed(1, 'Boracay White Beach', 'Aklan', beach, 3500,
     'White-sand beach destination with swimming and sunset walks.',
     'Dry season', 'Plan transport and accommodation ahead.').
seed(2, 'Chocolate Hills', 'Bohol', nature, 2000,
     'Distinctive rolling hills viewed from designated viewpoints.',
     'Dry season', 'Bring water and sun protection.').
seed(3, 'Intramuros', 'Manila', heritage, 1000,
     'Historic walled district with plazas, museums and walking routes.',
     'Cooler mornings', 'Wear comfortable shoes for walking.').
seed(4, 'Burnham Park', 'Baguio', city, 1500,
     'Urban park suited to relaxed walks and family activities.',
     'Cool dry days', 'Bring a light jacket and check local weather.').
seed(5, 'El Nido', 'Palawan', beach, 4500,
     'Coastal destination known for limestone scenery and island tours.',
     'Calm dry weather', 'Use authorized tour operators and follow local rules.').
seed(6, 'Banaue Rice Terraces', 'Ifugao', heritage, 2500,
     'Mountain landscapes featuring traditional rice terraces.',
     'Clear weather', 'Respect communities and arrange local guidance.').
seed(7, 'Siargao', 'Surigao del Norte', adventure, 4000,
     'Island destination with surfing and coastal activities.',
     'Depends on activity', 'Ask local operators about sea conditions.').
seed(8, 'Mayon Viewpoints', 'Albay', nature, 1800,
     'Viewpoints offering views of Mayon and surrounding landscapes.',
     'Clear mornings', 'Follow current local access restrictions.').

init_store :-
    store_path(Path),
    ( exists_file(Path)
    -> setup_call_cleanup(open(Path, read, In, [encoding(utf8)]),
                          json_read_dict(In, Rows, [value_string_as(atom)]), close(In)),
       maplist(row_term, Rows, Terms)
    ; findall(destination(I,N,P,C,B,D,S,T), seed(I,N,P,C,B,D,S,T), Terms)
    ),
    retractall(destination(_,_,_,_,_,_,_,_)),
    maplist(assertz, Terms),
    retractall(destination_photo(_,_)),
    retractall(destination_info(_,_)),
    ( nonvar(Rows) -> maplist(load_photo,Rows), maplist(load_info,Rows)
    ; forall(destination(I,N,P,_,_,_,_,_),load_info(_{id:I,name:N,province:P})) ).

info_field(address).
info_field(directions).
info_field(opening_hours).
info_field(entrance_fee).
info_field(contact_details).

tourism_info(Id, Info) :-
    (nonvar(Id), destination_info(Id,Saved) -> Info=Saved
    ; Info=_{address:'',directions:'',opening_hours:'',entrance_fee:'',contact_details:''}).

% Missing fields preserve existing information; explicit empty text clears it.
normalized_info(Id, Input, Info) :-
    must_be(dict,Input), tourism_info(Id,Existing),
    findall(Key-Value,
        (info_field(Key),
         (get_dict(Key,Input,Raw) -> true ; get_dict(Key,Existing,Raw)),
         must_be(atom,Raw), atom_length(Raw,Length),
         (Length =< 2000 -> true ; domain_error(tourism_information_length,Key)),
         normalize_space(atom(Value),Raw)), Pairs),
    dict_pairs(Info,_,Pairs).

load_info(Row) :-
    default_tourism_info(Row.name,Row.province,Defaults),
    WithDefaults=Defaults.put(Row),
    normalized_info(Row.id,WithDefaults,Info), assertz(destination_info(Row.id,Info)).

load_photo(Row) :-
    ( get_dict(photo,Row,Photo), atom(Photo), Photo \== ''
    -> assertz(destination_photo(Row.id,Photo)) ; true ).

photo_file(Id, File) :-
    destination_photo(Id,Relative), store_path(Store),
    file_directory_name(Store,Dir), directory_file_path(Dir,Relative,File).

% Copy selected files into the data folder; moving the original is safe.
save_destination(Id,N,P,C,B,D,S,T,Source) :-
    save_destination(Id,N,P,C,B,D,S,T,Source,_{}).

save_destination(Id,N,P,C,B,D,S,T,Source,Input) :-
    validate(N,P,C,B,D,S,T),
    normalized_info(Id,Input,Info),
    ( Source == '' -> Relative='', Copied=''
    ; nonvar(Id), photo_file(Id,Source)
    -> destination_photo(Id,Relative), Copied=''
    ; must_be(atom,Source),
      (exists_file(Source) -> true ; existence_error(file,Source)),
      file_name_extension(_,Ext,Source), uuid(UUID),
      file_name_extension(UUID,Ext,Name), directory_file_path(images,Name,Relative),
      store_path(Store), file_directory_name(Store,Dir),
      directory_file_path(Dir,Relative,Copied), file_directory_name(Copied,Images),
      make_directory_path(Images), copy_file(Source,Copied)
    ),
    catch(transaction(save_with_photo(Id,N,P,C,B,D,S,T,Relative,Info)), Error,
          ( (Copied \== '', exists_file(Copied) -> delete_file(Copied) ; true), throw(Error) )).

save_with_photo(Id,N,P,C,B,D,S,T,Relative,Info) :-
    (var(Id) -> findall(X,destination(X,_,_,_,_,_,_,_),Ids), max_list([0|Ids],Max),
               Id is Max+1,
               assertz(destination(Id,N,P,C,B,D,S,T)) ; true),
    retractall(destination_photo(Id,_)),
    (Relative == '' -> true ; assertz(destination_photo(Id,Relative))),
    retractall(destination_info(Id,_)), assertz(destination_info(Id,Info)),
    save_destination(Id,N,P,C,B,D,S,T).

row_term(R, destination(R.id,R.name,R.province,R.category,R.budget,
                        R.description,R.best_time,R.tips)) :-
    validate(R.name,R.province,R.category,R.budget,R.description,R.best_time,R.tips),
    must_be(positive_integer, R.id).

validate(N,P,C,B,D,S,T) :-
    maplist(nonblank, [N,P,D,S,T]),
    ( category(C) -> true ; domain_error(category, C) ),
    must_be(number, B),
    ( B >= 0 -> true ; domain_error(nonnegative_budget, B) ).
nonblank(A) :-
    must_be(atom, A), normalize_space(atom(Clean), A),
    ( Clean \== '' -> true ; domain_error(required_text, A) ).

% All filters are combined. A blank maximum budget means no ceiling.
search(Query, Category, MaxBudget, Id) :-
    destination(Id,N,P,C,B,D,_,_),
    ( Category == all -> true ; C == Category ),
    ( MaxBudget == '' -> true ; B =< MaxBudget ),
    tourism_info(Id,Info),
    atomic_list_concat([N,P,C,D,Info.address,Info.directions], ' ', Haystack),
    downcase_atom(Haystack, Lower), downcase_atom(Query, Needle),
    once(sub_atom(Lower, _, _, _, Needle)).

save_destination(Id,N,P,C,B,D,S,T) :-
    validate(N,P,C,B,D,S,T),
    findall(destination(I,A,E,F,G,H,J,K), destination(I,A,E,F,G,H,J,K), Existing),
    ( var(Id)
    -> findall(X, destination(X,_,_,_,_,_,_,_), Ids), max_list([0|Ids], Max), Id is Max+1,
       Remaining = Existing
    ; ( destination(Id,_,_,_,_,_,_,_) -> true ; existence_error(destination,Id) ),
      exclude(has_id(Id), Existing, Remaining)
    ),
    append(Remaining, [destination(Id,N,P,C,B,D,S,T)], Updated),
    persist(Updated),
    retractall(destination(Id,_,_,_,_,_,_,_)),
    assertz(destination(Id,N,P,C,B,D,S,T)).
has_id(Id, destination(Id,_,_,_,_,_,_,_)).

delete_destination(Id) :-
    ( destination(Id,_,_,_,_,_,_,_) -> true ; existence_error(destination,Id) ),
    findall(destination(I,N,P,C,B,D,S,T),
            (destination(I,N,P,C,B,D,S,T), I \= Id), Remaining),
    persist(Remaining), retractall(destination(Id,_,_,_,_,_,_,_)),
    retractall(destination_photo(Id,_)), retractall(destination_info(Id,_)).

term_row(destination(I,N,P,C,B,D,S,T), Row) :-
    (destination_photo(I,Photo) -> true ; Photo=''),
    tourism_info(I,Info),
    Row=Info.put(_{id:I,name:N,province:P,category:C,budget:B,description:D,best_time:S,tips:T,photo:Photo}).
persist(Terms) :-
    store_path(Path), file_directory_name(Path, Dir), make_directory_path(Dir),
    atom_concat(Path, '.tmp', Tmp), maplist(term_row, Terms, Rows),
    setup_call_cleanup(open(Tmp, write, Out, [encoding(utf8)]),
                       json_write_dict(Out, Rows, [width(100)]), close(Out)),
    rename_file(Tmp, Path).
