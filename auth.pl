:- module(auth, [init_auth/0, auth_handler/1, require_admin/0, api_error/1]).
:- use_module(library(http/http_session)).
:- use_module(library(http/http_json)).
:- use_module(library(crypto)).
:- use_module(library(filesex)).
:- dynamic auth_path/1, credential/2, setup_code/1, failed_attempts/2.
:- prolog_load_context(directory,Dir), directory_file_path(Dir,'data/admin.json',Path),
   assertz(auth_path(Path)).

init_auth :-
    http_set_session_options([create(noauto),cookie(lakbay_session),http_only(true),
                              samesite(strict),timeout(1800)]),
    retractall(credential(_,_)), retractall(setup_code(_)), retractall(failed_attempts(_,_)),
    auth_path(Path),
    (exists_file(Path)
    -> setup_call_cleanup(open(Path,read,In,[encoding(utf8)]),
          json_read_dict(In,Row,[value_string_as(atom)]),close(In)),
       assertz(credential(Row.username,Row.password_hash))
    ; crypto_n_random_bytes(16,Bytes), hex_bytes(Code,Bytes), assertz(setup_code(Code)),
      format(user_error,'~nFirst admin setup code: ~w~nOpen Admin login in the browser to create your account.~n',[Code])).

current_admin(User) :- http_in_session(_), http_session_data(admin(User)).
require_admin :-
    (current_admin(_) -> true ; throw(auth_error(401,'Admin login is required to change destinations.'))).

api_error(auth_error(Status,Message)) :- !,
    reply_json_dict(_{error:Message},[status(Status)]).
api_error(Error) :-
    message_to_string(Error,Message), reply_json_dict(_{error:Message},[status(400)]).

auth_handler(Request) :-
    format('Cache-Control: no-store~n'),
    catch(with_mutex(lakbay_auth,auth_request(Request)),Error,api_error(Error)).

auth_request(Request) :- memberchk(method(get),Request), !, auth_reply.
auth_request(Request) :-
    memberchk(method(post),Request), !,
    (memberchk(x_tourism_client(lakbay),Request) -> true
    ; throw(auth_error(403,'Invalid request.'))),
    (memberchk(content_length(Size),Request), Size =< 4096 -> true
    ; throw(auth_error(400,'Request is too large.'))),
    http_read_json_dict(Request,Body,[value_string_as(atom)]),
    auth_action(Body), auth_reply.
auth_request(_) :- throw(auth_error(405,'Method not allowed.')).

auth_reply :-
    (current_admin(User) -> Role=admin ; Role=tourist, User=''),
    (credential(_,_) -> Setup=false ; Setup=true),
    reply_json_dict(_{role:Role,username:User,setup_required:Setup}).

auth_action(Body) :- Body.action == logout, !,
    (http_in_session(Id) -> http_close_session(Id) ; true).
auth_action(Body) :- Body.action == setup, !,
    (credential(_,_) -> throw(auth_error(403,'An admin account already exists.')) ; true),
    check_throttle,
    (get_dict(code,Body,Code), setup_code(Code) -> true ; login_failed),
    validate_login_input(Body),
    atom_length(Body.password,Length),
    (Length >= 12 -> true ; throw(auth_error(400,'Use a password with at least 12 characters.'))),
    normalize_space(atom(User),Body.username),
    (User \== '' -> true ; throw(auth_error(400,'Enter a username.'))),
    crypto_password_hash(Body.password,Hash),
    auth_path(Path), file_directory_name(Path,Dir), make_directory_path(Dir),
    atom_concat(Path,'.tmp',Tmp),
    setup_call_cleanup(open(Tmp,write,Out,[encoding(utf8)]),
        json_write_dict(Out,_{username:User,password_hash:Hash}),close(Out)),
    rename_file(Tmp,Path), assertz(credential(User,Hash)), retractall(setup_code(_)),
    login_session(User).
auth_action(Body) :- Body.action == login, !,
    check_throttle, validate_login_input(Body),
    normalize_space(atom(User),Body.username),
    (credential(User,Hash), crypto_password_hash(Body.password,Hash)
    -> login_session(User) ; login_failed).
auth_action(_) :- throw(auth_error(400,'Unknown login action.')).

validate_login_input(Body) :-
    (get_dict(username,Body,U), atom(U), atom_length(U,UL), UL>0, UL=<80,
     get_dict(password,Body,P), atom(P), atom_length(P,PL), PL>0, PL=<256
    -> true ; throw(auth_error(400,'Enter a username and password (maximum 80 and 256 characters).'))).

login_session(User) :-
    http_open_session(_,[renew(true)]), http_session_assert(admin(User)),
    retractall(failed_attempts(_,_)).
check_throttle :-
    get_time(Now),
    (failed_attempts(Count,Until), Count >= 5, Now < Until
    -> throw(auth_error(429,'Too many attempts. Try again in one minute.'))
    ; (failed_attempts(_,Until), Now >= Until -> retractall(failed_attempts(_,_)) ; true)).
login_failed :-
    get_time(Now),
    (retract(failed_attempts(Previous,_)) -> Count is Previous+1 ; Count=1),
    Until is Now+60, assertz(failed_attempts(Count,Until)),
    throw(auth_error(401,'Incorrect username, password, or setup code.')).
