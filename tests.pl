:- use_module(directory).
:- use_module(library(plunit)).
:- ensure_loaded(tourism).

:- begin_tests(directory).

setup_store(Original, Tmp) :-
    retract(directory:store_path(Original)),
    tmp_file(tourism_test, Tmp), assertz(directory:store_path(Tmp)), init_store.
cleanup_store(Original, Tmp) :-
    retractall(directory:store_path(_)), assertz(directory:store_path(Original)),
    (exists_file(Tmp) -> delete_file(Tmp) ; true),
    retractall(directory:destination(_,_,_,_,_,_,_,_)).

test(search_and_persistence, [setup(setup_store(O,T)), cleanup(cleanup_store(O,T))]) :-
    findall(I,search('MANILA',all,'',I),[3]),
    findall(I,search('',nature,2000,I),[2,8]),
    findall(I,search('',beach,100,I),[]),
    save_destination(Id,'Test Island','Test Province',beach,100,'Description','Summer','Tips'),
    assertion(Id == 9),
    save_destination(Id,'Updated Island','Test Province',beach,200,'Description','Summer','Tips'),
    init_store,
    assertion(destination(Id,'Updated Island',_,_,200,_,_,_)),
    delete_destination(Id), init_store,
    assertion(\+ destination(Id,_,_,_,_,_,_,_)).

test(empty_name, [throws(error(domain_error(required_text,_),_))]) :-
    save_destination(_,'  ','Province',beach,1,'Description','Season','Tips').
test(negative_budget, [throws(error(domain_error(nonnegative_budget,_),_))]) :-
    save_destination(_,'Name','Province',beach,-1,'Description','Season','Tips').
test(invalid_category, [throws(error(domain_error(category,_),_))]) :-
    save_destination(_,'Name','Province',unknown,1,'Description','Season','Tips').

test(gui_layout_and_rows, [setup(setup_store(O,T)), cleanup(cleanup_store(O,T))]) :-
    setup_call_cleanup(user:build_window(Window),
        (send(Window,open),
         get(Window,attribute,photo_panel,Photo),
         get(Window,member,destinations,List),
         get(List,dict,Dict), get(Dict,members,Members), get(Members,size,Count),
         assertion(Count == 8),
         forall(member(Key,['1','2','8']),
             (send(List,selection,Key),user:show_details(Window),
              get(Photo,area,Area),get(Area,x,X),get(Area,y,Y),
              get(Area,width,W),get(Area,height,H),
              assertion([X,Y,W,H] == [535,283,408,120]),
              get(Window,member,details,Details),get(Details,caret,Caret),
              assertion(Caret == 0))),
         user:set_value(Window,search_text,'no matching destination'),user:refresh(Window),
         get(Photo,area,EmptyArea),get(EmptyArea,x,535),get(EmptyArea,y,283)),
        send(Window,destroy)).

test(gui_save_button, [forall(member(Amount,['1500','500.00','500.50'])),
                       setup(setup_store(O,T)), cleanup(cleanup_store(O,T))]) :-
    setup_call_cleanup(user:build_window(Parent),
        setup_call_cleanup(user:build_edit_form(Parent,new,Form),
            ( get(Form,member,save,Button),
              send(Button,execute),
              get(Form,member,feedback,Feedback),
              get(Feedback,selection,Message),
              assertion(Message == 'Please fill in the Name field.'),
              forall(member(Field-Value,[name-'GUI Test',province-'Province',
                  description-'Description',best_time-'Summer',tips-'Tips']),
                  user:set_value(Form,Field,Value)),
              user:set_value(Form,budget_php,'PHP 500'),
              send(Button,execute),
              get(Feedback,selection,BudgetMessage),
              assertion(BudgetMessage == 'Budget must be a number such as 1500 or 1500.50 (no PHP or commas).'),
              user:set_value(Form,budget_php,Amount),
              send(Button,execute),
              assertion(\+ object(Form)),
              get(Parent,member,status,SaveStatus),get(SaveStatus,selection,SavedMessage),
              assertion(SavedMessage == 'Saved: GUI Test'),
              init_store,
              atom_number(Amount,Expected),
              assertion(destination(9,'GUI Test','Province',beach,Expected,_,_,_)),
              setup_call_cleanup(user:build_edit_form(Parent,9,EditForm),
                  (user:set_value(EditForm,budget_php,'750.25'),
                   get(EditForm,member,save,EditButton), send(EditButton,execute),
                   init_store,
                   assertion(destination(9,'GUI Test','Province',beach,750.25,_,_,_))),
                  (object(EditForm) -> send(EditForm,destroy) ; true))
            ),
            (object(Form) -> send(Form,destroy) ; true)),
        send(Parent,destroy)).

test(edit_form_prefills_selected_record,
     [setup(setup_store(O,T)), cleanup(cleanup_store(O,T))]) :-
    setup_call_cleanup(user:build_window(Parent),
        (get(Parent,member,destinations,List),send(List,selection,'3'),
         user:selected(Parent,Id),
         destination(Id,N,P,C,B,D,S,Tips),atom_number(BudgetText,B),
         setup_call_cleanup(user:build_edit_form(Parent,Id,Form),
             forall(member(Field-Expected,[name-N,province-P,category-C,
                       budget_php-BudgetText,description-D,best_time-S,tips-Tips]),
                    (user:value(Form,Field,Actual),assertion(Actual == Expected))),
             send(Form,destroy))),
        send(Parent,destroy)).

test(edit_text_is_visible,
     [setup(setup_store(O,T)), cleanup(cleanup_store(O,T))]) :-
    setup_call_cleanup(user:build_window(Parent),
        setup_call_cleanup(user:build_edit_form(Parent,3,Form),
            forall(member(Field,[name,province,description,best_time,tips,budget_php,image_path]),
                (get(Form,member,Field,Item),get(Item,value_text,Text),
                 get(Text,colour,Foreground),get(Foreground,name,FG),
                 get(Text,background,Background),get(Background,name,BG),
                 assertion(FG == black),assertion(BG == white))),
            send(Form,destroy)),
        send(Parent,destroy)).

:- end_tests(directory).

:- begin_tests(photos).

test(quoted_windows_path) :-
    user:normalize_photo_path(' "C:\\Users\\Example User\\Downloads\\Boracay-Aklan.jpg" ',Path),
    assertion(Path == 'C:/Users/Example User/Downloads/Boracay-Aklan.jpg').

test(empty_photo_path) :- user:normalize_photo_path('', '').

le(_,0,_) :- !.
le(Stream,Count,Value) :-
    Byte is Value /\ 255, put_byte(Stream,Byte),
    Next is Value >> 8, Remaining is Count-1, le(Stream,Remaining,Next).

test(copy_reload_render_remove,
     [setup(plunit_directory:setup_store(O,T)),
      cleanup(plunit_directory:cleanup_store(O,T))]) :-
    tmp_file_stream(text,Source,Stream),
    close(Stream),
    % A real 800x400 BMP exercises fitting a large image on Windows.
    setup_call_cleanup(open(Source,write,Bmp,[type(binary)]),
        (put_byte(Bmp,66),put_byte(Bmp,77),
         le(Bmp,4,960054),le(Bmp,4,0),le(Bmp,4,54),
         le(Bmp,4,40),le(Bmp,4,800),le(Bmp,4,400),
         le(Bmp,2,1),le(Bmp,2,24),le(Bmp,4,0),le(Bmp,4,960000),
         forall(between(1,16,_),put_byte(Bmp,0)),
         forall(between(1,960000,_),put_byte(Bmp,120))),close(Bmp)),
    setup_call_cleanup(true,
        ( user:valid_photo(Source),
          save_destination(Id,'Photo place','Province',nature,500.5,'Description','Morning','Tips',Source),
          photo_file(Id,Copied), assertion(exists_file(Copied)),
          setup_call_cleanup(true,
              ( init_store, assertion(photo_file(Id,Copied)),
                setup_call_cleanup(user:build_window(Window),
                    (get(Window,attribute,photo_panel,Panel),
                     user:draw_photo(Panel,Copied),
                     get(Panel,member,destination_photo,ClickablePhoto),
                     assertion(object(ClickablePhoto)),
                     setup_call_cleanup(user:build_photo_viewer(Copied,Viewer),
                         (send(Viewer,open),send(Viewer,status,full_screen),
                          get(Viewer,member,close_photo,CloseButton),send(CloseButton,execute),
                          assertion(\+ object(Viewer))),
                         (object(Viewer) -> send(Viewer,destroy) ; true)),
                     user:thumbnail_file(Copied,Preview),
                     setup_call_cleanup(new(PreviewImage,image(Preview)),
                         (get(PreviewImage,size,PreviewSize),
                          get(PreviewSize,width,PreviewWidth),get(PreviewSize,height,PreviewHeight),
                          assertion(PreviewWidth == 240),assertion(PreviewHeight == 120)),
                         send(PreviewImage,free)),
                     user:display_photo(Window,'missing-photo.jpg'),
                     user:display_photo(Window,'')),
                    send(Window,destroy)),
                save_destination(Id,'Photo place','Province',nature,500.5,'Edited','Morning','Tips'),
                init_store, assertion(photo_file(Id,Copied)),
                save_destination(Id,'Photo place','Province',nature,500.5,'Edited','Morning','Tips',''),
                init_store, assertion(\+ photo_file(Id,_))
              ), (delete_file(Copied),atom_concat(Copied,'.thumb-v2.bmp',Thumb),
                  (exists_file(Thumb) -> delete_file(Thumb) ; true)))
        ), delete_file(Source)).

:- end_tests(photos).
