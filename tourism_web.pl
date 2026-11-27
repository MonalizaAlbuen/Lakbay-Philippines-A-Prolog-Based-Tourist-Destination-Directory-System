:- module(tourism_web, [main/0, start/1, stop/1]).
:- use_module(directory).
:- use_module(auth).
:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_files)).
:- use_module(library(http/http_json)).
:- use_module(library(http/http_parameters)).
:- use_module(library(www_browser)).
:- use_module(library(base64)).
:- use_module(library(error)).
:- dynamic web_root/1.
:- prolog_load_context(directory, Dir), directory_file_path(Dir, web, Web), assertz(web_root(Web)).

:- http_handler(root(api/destinations), api, []).
:- http_handler(root(api/photo), photo, []).
:- http_handler(root(api/auth), auth_handler, []).
:- http_handler(root(.), assets, [prefix]).

main :-
    start(8080),
    format('Tourism GUI: http://127.0.0.1:8080~nKeep this process running. Press Ctrl+C to stop.~n'),
    catch(www_open_url('http://127.0.0.1:8080'), _, true),
    thread_get_message(stop).

start(Port) :- init_store, init_auth, http_server(http_dispatch, [port('127.0.0.1':Port)]).
stop(Port) :- http_stop_server('127.0.0.1':Port, []).
assets(Request) :- web_root(Root), http_reply_from_files(Root, [], Request).

api(Request) :-
    catch(with_mutex(tourism_store, api_request(Request)), Error,
          api_error(Error)).

api_request(Request) :-
    memberchk(method(get), Request), !,
    findall(Row, destination_row(Row), Rows),
    findall(C, category(C), Categories),
    reply_json_dict(_{destinations:Rows, categories:Categories}).
api_request(Request) :-
    memberchk(method(post), Request), !,
    require_admin,
    % Custom header and JSON prevent cross-origin form submissions to this local app.
    (memberchk(x_tourism_client('lakbay'), Request) -> true ; permission_error(write, api, request)),
    (memberchk(content_length(Size), Request), Size =< 15000000 -> true ; domain_error(request_size, request)),
    http_read_json_dict(Request, Body, [value_string_as(atom)]),
    mutate(Body), reply_json_dict(_{ok:true}).
api_request(_) :- permission_error(access, method, api).

destination_row(Row) :-
    destination(I,N,P,C,B,D,S,T),
    (photo_file(I,_) -> format(atom(Photo), '/api/photo?id=~d', [I]) ; Photo=''),
    tourism_info(I,Info),
    Row=Info.put(_{id:I,name:N,province:P,category:C,budget:B,description:D,best_time:S,tips:T,photo:Photo}).

mutate(Body) :-
    (Body.action == delete -> must_be(positive_integer, Body.id), delete_destination(Body.id)
    ; Body.action == save ->
      (Body.id == null -> true ; Id=Body.id, must_be(positive_integer, Id),
       (destination(Id,_,_,_,_,_,_,_) -> true ; existence_error(destination, Id))),
      directory:validate(Body.name,Body.province,Body.category,Body.budget,Body.description,Body.best_time,Body.tips),
      setup_call_cleanup(prepare_photo(Body,Id,Source,Temp),
          save_destination(Id,Body.name,Body.province,Body.category,Body.budget,
                           Body.description,Body.best_time,Body.tips,Source,Body),
          (Temp == '' -> true ; delete_file(Temp)))
    ; domain_error(action, Body.action)).

prepare_photo(Body,Id,Source,Temp) :-
    (get_dict(image, Body, Image), Image \== '' ->
       atomic_list_concat([Header,Encoded], ',', Image),
       (memberchk(Header-Ext,['data:image/jpeg;base64'-jpg,'data:image/png;base64'-png,
                             'data:image/gif;base64'-gif,'data:image/bmp;base64'-bmp])
        -> true ; domain_error(image_type, Header)),
       (base64_encoded(Bytes, Encoded, [encoding(iso_latin_1)]) -> true ; domain_error(image_data, image)),
       string_length(Bytes, Length), (Length =< 10000000 -> true ; domain_error(image_size, Length)),
       tmp_file(tourism_upload, Base), file_name_extension(Base, Ext, Temp), Source=Temp,
       setup_call_cleanup(open(Temp,write,Out,[type(binary)]),
                          (string_codes(Bytes,Codes), maplist(put_byte(Out),Codes)),close(Out))
    ; Temp='',
      (get_dict(remove_photo,Body,true) -> Source=''
      ; nonvar(Id), photo_file(Id,Existing) -> Source=Existing
      ; Source='')).

photo(Request) :-
    http_parameters(Request, [id(Id,[integer])]),
    (photo_file(Id,Path), exists_file(Path)
    -> http_reply_file(Path, [unsafe(true),cache(false)], Request)
    ; throw(http_reply(not_found('Photo unavailable')))).
