:- use_module(tourism_web).
:- use_module(directory).
:- use_module(library(plunit)).
:- use_module(library(http/http_client)).
:- use_module(library(http/http_json)).
:- use_module(library(filesex)).

:- begin_tests(web).
:- dynamic original_auth_path/1, admin_cookie/1.
setup_web(Original,Temp) :-
    retract(directory:store_path(Original)), tmp_file(tourism_web_test,Temp),
    make_directory(Temp), directory_file_path(Temp,'destinations.json',Store),
    assertz(directory:store_path(Store)),
    retract(auth:auth_path(AuthOriginal)), assertz(original_auth_path(AuthOriginal)),
    directory_file_path(Temp,'admin.json',AuthFile), assertz(auth:auth_path(AuthFile)),
    tourism_web:start(18081),
    auth:setup_code(Code),
    auth_post(_{action:setup,code:Code,username:admin,password:'test-password-123'},_,200,Headers),
    memberchk(set_cookie(set_cookie(lakbay_session,Token,_)),Headers),
    atom_concat('lakbay_session=',Token,Cookie), assertz(admin_cookie(Cookie)).
cleanup_web(Original,Temp) :-
    tourism_web:stop(18081), retractall(directory:store_path(_)),
    assertz(directory:store_path(Original)), init_store,
    retractall(auth:auth_path(_)), retract(original_auth_path(AuthOriginal)),
    assertz(auth:auth_path(AuthOriginal)), retractall(admin_cookie(_)),
    retractall(auth:credential(_,_)), retractall(auth:setup_code(_)),
    delete_directory_and_contents(Temp).
auth_post(Body,Reply,Status,Headers) :-
    http_post('http://127.0.0.1:18081/api/auth',json(Body),Reply,
        [json_object(dict),status_code(Status),reply_header(Headers),request_header('X-Tourism-Client'=lakbay)]).
post(Body,Reply,Status) :-
    admin_cookie(Cookie),
    http_post('http://127.0.0.1:18081/api/destinations', json(Body), Reply,
              [json_object(dict),status_code(Status),request_header('Cookie'=Cookie),
               request_header('X-Tourism-Client'=lakbay)]).

test(browser_api_lifecycle, [setup(setup_web(O,T)),cleanup(cleanup_web(O,T))]) :-
    http_get('http://127.0.0.1:18081/',HTML,[to(string)]),
    assertion(sub_string(HTML,_,_,_,'The destination collection')),
    http_get('http://127.0.0.1:18081/style.css',CSS,[to(string)]),
    assertion(sub_string(CSS,_,_,_,'@media')),
    http_get('http://127.0.0.1:18081/api/destinations',Initial,[json_object(dict)]),
    length(Initial.destinations,8),
    Row=_{action:save,id:null,name:'Web test',province:'Province',category:nature,
          budget:1250.50,description:'A <test> & description',best_time:'Morning',tips:'Bring water'},
    post(Row,_,200), assertion(destination(9,'Web test',_,_,1250.50,_,_,_)),
    Edit=Row.put(_{id:9,budget:42.25,image:'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7'}),
    post(Edit,_,200), init_store,
    assertion(destination(9,_,_,_,42.25,_,_,_)),
    assertion(photo_file(9,_)),
    http_get('http://127.0.0.1:18081/api/photo?id=9',_,[status_code(200),to(string)]),
    post(Row.put(_{id:9,remove_photo:true}),_,200),
    assertion(\+ photo_file(9,_)),
    post(Row.put(_{budget: -1}),Bad,400), assertion(get_dict(error,Bad,_)),
    http_post('http://127.0.0.1:18081/api/destinations',json(_{action:delete,id:9}),_,
              [status_code(401),json_object(dict)]),
    assertion(destination(9,_,_,_,_,_,_,_)),
    post(_{action:delete,id:9},_,200), init_store,
    assertion(\+ destination(9,_,_,_,_,_,_,_)).
test(visitor_information, [setup(setup_web(O,T)),cleanup(cleanup_web(O,T))]) :-
    tourism_info(1,Legacy), assertion(Legacy.address == 'White Beach, Boracay Island, Malay, Aklan'),
    Row=_{action:save,id:null,name:'Visitor test',province:'Province',category:nature,
          budget:100,description:'Description',best_time:'Morning',tips:'Tips',
          address:'  Test Street  ',directions:'Take the test shuttle',opening_hours:'Sample hours',
          entrance_fee:'Free',contact_details:'Example tourism office'},
    post(Row,_,200), init_store,
    tourism_info(9,Info), assertion(Info.address == 'Test Street'),
    assertion(Info.directions == 'Take the test shuttle'),
    assertion(Info.opening_hours == 'Sample hours'),
    assertion(Info.entrance_fee == 'Free'),
    assertion(Info.contact_details == 'Example tourism office'),
    findall(I,search('test street',all,'',I),[9]),
    http_get('http://127.0.0.1:18081/api/destinations',Response,[json_object(dict)]),
    member(Saved,Response.destinations), Saved.id == 9,
    assertion(Saved.address == "Test Street"),
    % Older callers must preserve the additional fields when saving.
    save_destination(9,'Updated','Province',nature,200,'Description','Morning','Tips'),
    save_destination(9,'Updated','Province',nature,200,'Description','Morning','Tips',''),
    init_store, tourism_info(9,Preserved), assertion(Preserved.address == 'Test Street'),
    post(Row.put(_{id:9,address:'',entrance_fee:'PHP 50 (sample)'}),_,200),
    init_store, tourism_info(9,Edited), assertion(Edited.address == ''),
    assertion(Edited.entrance_fee == 'PHP 50 (sample)'),
    post(Row.put(_{id:9,address:123}),_,400),
    init_store, tourism_info(9,Unchanged), assertion(Unchanged.address == ''),
    post(_{action:delete,id:9},_,200),
    assertion(\+ directory:destination_info(9,_)),
    % Reusing an ID must not inherit information from a deleted destination.
    save_destination(New,'New','Province',nature,100,'Description','Morning','Tips'),
    assertion(New == 9), tourism_info(New,Clean), assertion(Clean.entrance_fee == '').
test(admin_and_tourist_access, [setup(setup_web(O,T)),cleanup(cleanup_web(O,T))]) :-
    http_get('http://127.0.0.1:18081/api/auth',Guest,[json_object(dict)]),
    assertion(Guest.role == "tourist"), assertion(Guest.setup_required == false),
    http_post('http://127.0.0.1:18081/api/destinations',json(_{action:delete,id:1}),_,
        [status_code(401),json_object(dict),request_header('X-Tourism-Client'=lakbay)]),
    assertion(destination(1,_,_,_,_,_,_,_)),
    auth_post(_{action:login,username:admin,password:wrong},_,401,_),
    auth_post(_{action:setup,username:other,password:'another-password'},_,403,_),
    auth_post(_{action:login,username:admin,password:'test-password-123'},Logged,200,Headers),
    assertion(Logged.role == "admin"),
    memberchk(set_cookie(set_cookie(lakbay_session,Token,Options)),Headers),
    assertion(memberchk(httponly=true,Options)),
    atom_concat('lakbay_session=',Token,Cookie),
    http_post('http://127.0.0.1:18081/api/auth',json(_{action:logout}),Out,
        [json_object(dict),request_header('Cookie'=Cookie),request_header('X-Tourism-Client'=lakbay)]),
    assertion(Out.role == "tourist"),
    http_post('http://127.0.0.1:18081/api/destinations',json(_{action:delete,id:1}),_,
        [status_code(401),json_object(dict),request_header('Cookie'=Cookie),request_header('X-Tourism-Client'=lakbay)]),
    auth:auth_path(File), read_file_to_string(File,Text,[]),
    assertion(\+ sub_string(Text,_,_,_,'test-password-123')).
:- end_tests(web).
