:- use_module(library(pce)).
:- use_module(directory).
:- use_module(library(pce_util)).
:- use_module(library(find_file)).
:- use_module(library(process)).
:- dynamic photo_resize_script/1.
:- prolog_load_context(directory,Dir),
   directory_file_path(Dir,'resize-photo.ps1',Script), assertz(photo_resize_script(Script)).

main :- tourism_web:main.

:- use_module(tourism_web, []).

desktop_main :-
    catch(init_store, E, (print_message(error,E), halt(1))),
    build_window(Window), send(Window, open).

build_window(D) :-
    init_theme,
    new(D, dialog('Tourism Information and Destination Directory System')),
    send(D, background, colour('lakbay_background')),
    send(D, size, size(1000,720)),
    new(Banner, box(1000,116)), send(Banner, pen, 0),
    send(Banner, fill_pattern, colour('lakbay_forest')), send(D, display, Banner, point(0,0)),
    heading(D, brand, 'L A K B A Y   /   PHILIPPINES', 24, 15, 11, 'lakbay_mint'),
    heading(D, title, 'Your next discovery starts here.', 24, 39, 25, 'white'),
    heading(D, subtitle, 'Explore places. Plan your day. Keep your favorite destinations in one directory.',
            24, 82, 11, 'lakbay_pale'),
    heading(D, search_heading, 'FIND YOUR NEXT STOP',24,132,11,'lakbay_forest'),
    new(Q,text_item(search_text,'')), style_input(Q,'Search places',27),
    send(D,display,Q,point(24,162)),
    new(C, menu(category, cycle)),
    send(C, append, all), forall(category(X), send(C, append, X)),
    send(C,label,'Category'), send(C,colour,colour('lakbay_forest')),
    send(D,display,C,point(410,162)),
    new(B,text_item(max_budget_php,'')), style_input(B,'Max PHP/day',10),
    send(D,display,B,point(630,162)),
    action(D,search,'Search',message(@prolog,refresh,D),24,202),
    action(D,reset,'Clear filters',message(@prolog,reset_filters,D),134,202),
    heading(D,status,'',270,208,11,'lakbay_muted'),
    heading(D,list_title,'DESTINATION DIRECTORY',24,254,11,'lakbay_forest'),
    heading(D,details_title,'A CLOSER LOOK',535,254,11,'lakbay_forest'),
    new(L, list_browser(@default,54,14)), send(L,name,destinations),
    send(L,font,font(helvetica,roman,11)),
    send(L,background,colour('white')), send(L,colour,colour('lakbay_ink')),
    send(L,style,destination,style(colour := colour(lakbay_ink), background := colour(white))),
    send(L,selection_style,style(colour := colour(white), background := colour(lakbay_forest))),
    send(D,display,L,point(24,283)),
    send(L, select_message, message(@prolog, show_details, D)),
    % A device is embedded graphics; a picture is a separate native window
    % and can be repositioned by the dialog's window layout on Windows.
    new(Photo,device),
    send(Photo,name,photo),
    send(D,display,Photo,point(535,283)),
    send(D,attribute,photo_panel,Photo),
    new(Info, editor(@default,48,8)), send(Info,name,details),
    send(Info,wrap,word),
    send(Info,font,font(helvetica,roman,11)),
    send(Info,background,colour('white')), send(Info,colour,colour('lakbay_ink')),
    send(Info, editable, @off), send(D,display,Info,point(535,417)),
    heading(D,feedback,'',24,610,11,'lakbay_error'),
    action(D,add,'+ Add destination',message(@prolog,edit_form,D,new),24,643),
    action(D,edit,'Edit selected',message(@prolog,edit_selected,D),190,643),
    action(D,delete,'Delete',message(@prolog,delete_selected,D),335,643),
    action(D,close,'Close',message(D,destroy),865,643),
    heading(D,note,'Demo budgets in PHP / person / day. Travel to the destination is excluded.',
            24,691,10,'lakbay_muted'),
    refresh(D).

% Shared visual styles keep the directory and edit form consistent.
% Explicit RGB values also work on Windows, where hex colour names do not.
init_theme :-
    forall(member(Name-R-G-B,
                  [lakbay_background-241-245-242, lakbay_forest-22-63-56,
                   lakbay_mint-174-214-190, lakbay_pale-210-229-218,
                   lakbay_muted-82-106-96, lakbay_ink-32-61-52,
                   lakbay_error-164-61-50]),
           new(_,colour(Name,R,G,B))),
    send(@display,background,colour(white)),
    send(@display,foreground,colour(lakbay_ink)).

heading(D,Name,Text,X,Y,Size,Color) :-
    new(Label,label(Name,Text)), send(Label,font,font(helvetica,bold,Size)),
    send(Label,colour,colour(Color)), send(D,display,Label,point(X,Y)).

style_input(Item,Label,Length) :-
    send(Item,label,Label), send(Item,length,Length),
    send(Item,value_font,font(helvetica,roman,12)),
    send(Item,colour,colour('lakbay_ink')), send(Item,background,colour('white')),
    style_input_value(Item).

% XPCE draws input text through a separate graphical object. Styling only
% the enclosing item can leave its actual value unreadable on Windows.
style_input_value(Item) :-
    get(Item,value_text,ValueText),
    send(ValueText,colour,colour(black)),
    send(ValueText,background,colour(white)).

action(D,Name,Label,Message,X,Y) :-
    new(Button,button(Name,Message)), send(Button,label,Label),
    send(Button,font,font(helvetica,bold,11)), send(Button,colour,colour('lakbay_forest')),
    send(D,display,Button,point(X,Y)).

value(D, Name, Value) :- get(D, member, Name, Item), get(Item, selection, Value).
set_value(D, Name, Value) :- get(D, member, Name, Item), send(Item, selection, Value).
notice(D, Text) :-
    ( get(D, member, feedback, Label)
    -> send(Label, selection, Text)
    ; send(D, report, warning, '%s', Text) ).
report_error(D, Error) :- message_to_string(Error, Message), notice(D, Message).

budget_value(Text, Budget) :-
    normalize_space(atom(Clean), Text),
    ( Clean == '' -> Budget = ''
    ; catch(atom_number(Clean, Budget), _, fail), Budget >= 0 ).

refresh(D) :-
    value(D, search_text, Q), value(D, category, C), value(D, max_budget_php, Text),
    ( budget_value(Text, B)
    -> get(D, member, destinations, L), send(L, clear),
       findall(Id, search(Q,C,B,Id), Ids),
       forall(member(Id,Ids), append_destination(L,Id)),
       length(Ids, Count), format(atom(Status), '~d destination(s) found', [Count]),
       get(D, member, status, Label), send(Label, selection, Status),
       get(D, member, details, Info), send(Info, clear),
       ( Ids = [First|_]
       -> atom_number(FirstKey,First), send(L,selection,FirstKey), show_details(D)
       ; display_photo(D,''),
         send(Info, append, 'No destinations found.\n\nTry another search, raise your budget, or clear the filters.') ),
       notice(D,'')
    ; notice(D, 'Enter a nonnegative budget number, or leave it blank.') ).

append_destination(L, Id) :-
    destination(Id,N,P,_,B,_,_,_), atom_number(Key,Id),
    format(atom(Label), '~w  /  ~w  /  PHP ~2f', [N,P,B]),
    new(Item,dict_item(Key,Label)), send(Item,style,destination),
    send(L, append, Item).

reset_filters(D) :-
    set_value(D,search_text,''), set_value(D,category,all),
    set_value(D,max_budget_php,''), refresh(D).

selected(D, Id) :-
    get(D, member, destinations, L), get(L, selection, Item), Item \== @nil,
    get(Item, key, Key), atom_number(Key, Id).
show_details(D) :-
    ( selected(D, Id)
    -> destination(Id,N,P,C,B,Desc,Season,Tips),
       format(atom(Text), '~w\nLocation: ~w\nCategory: ~w\nDemo daily budget: PHP ~2f\n\n~w\n\nSuggested timing: ~w\nVisitor tips: ~w\n\nSample directory content; verify schedules, conditions and prices before travel.',
              [N,P,C,B,Desc,Season,Tips]),
       get(D, member, details, Info), send(Info, clear), send(Info, append, Text),
       send(Info,caret,0), send(Info,scroll_to,0),
       (photo_file(Id,Photo) -> true ; Photo=''), display_photo(D,Photo)
    ; true ).

edit_selected(D) :-
    ( selected(D, Id) -> edit_form(D,Id) ; notice(D,'Select a destination first.') ).

edit_form(Parent, Id) :-
    build_edit_form(Parent, Id, F),
    send(F, open_centered).

build_edit_form(Parent, Id, F) :-
    ( Id == new -> N='', P='', C=beach, B=0, Desc='', S='', T=''
    ; destination(Id,N,P,C,B,Desc,S,T) ),
    new(F, dialog('Destination details')),
    send(F,background,colour('lakbay_background')), send(F,gap,size(14,14)),
    (Id == new -> FormTitle='Add a new discovery' ; FormTitle='Edit destination'),
    new(FormHeading,label(form_title,FormTitle)),
    send(FormHeading,font,font(helvetica,bold,20)), send(FormHeading,colour,colour('lakbay_forest')),
    send(F,append,FormHeading),
    send(F, append, label(help, 'Complete the destination fields. A photo is optional.')),
    forall(member(Name-Val, [name-N,province-P,description-Desc,best_time-S,tips-T]),
           (new(Item, text_item(Name,Val)),
            send(Item,length,50), send(Item,value_font,font(helvetica,roman,12)),
            send(Item,colour,colour('lakbay_ink')), send(Item,background,colour('white')),
            style_input_value(Item),
            send(F,append,Item))),
    send(F, append, new(Menu, menu(category,cycle))),
    forall(category(Cat),send(Menu,append,Cat)), send(Menu,selection,C),
    % A numeric initial value makes XPCE infer an integer-only field.
    % Read text instead so decimal amounts reach our own validation.
    atom_number(BudgetText, B),
    new(BudgetItem,text_item(budget_php,BudgetText)),
    style_input(BudgetItem,'Budget PHP / day',20), send(F,append,BudgetItem),
    (Id \== new, photo_file(Id,PhotoPath) -> true ; PhotoPath=''),
    send(F,attribute,photo_path,PhotoPath),
    new(PathItem,text_item(image_path,PhotoPath)),
    style_input(PathItem,'Image path (optional)',50), send(F,append,PathItem),
    photo_caption(PhotoPath,PhotoCaption),
    send(F,append,label(photo_status,PhotoCaption)),
    send(F,append,button(choose_image,message(@prolog,choose_image,F))),
    send(F,append,button(remove_image,message(@prolog,set_form_photo,F,'')),right),
    send(F, append, new(Feedback,label(feedback, ''))),
    send(Feedback,colour,colour('lakbay_error')),
    send(F, append, button(save,message(@prolog,save_form,Parent,F,Id))),
    send(F, append, button(cancel,message(F,destroy)), right),
    send(F, transient_for, Parent), send(F, modal, transient).

save_form(Parent,F,Key) :-
    value(F,name,N), value(F,province,P), value(F,category,C),
    value(F,description,D), value(F,best_time,S), value(F,tips,T), value(F,budget_php,Text),
    ( member(Field-Content, ['Name'-N,'Province'-P,'Description'-D,'Best time'-S,'Tips'-T]),
      normalize_space(atom(''),Content)
    -> format(atom(Message), 'Please fill in the ~w field.', [Field]), notice(F,Message)
    ; budget_value(Text,B), number(B)
    -> ( Key == new -> true ; Id=Key ),
       catch((form_photo_path(F,PhotoPath),
              save_destination(Id,N,P,C,B,D,S,T,PhotoPath),
              reset_filters(Parent),
              get(Parent,member,destinations,List), atom_number(SavedKey,Id),
              send(List,selection,SavedKey), show_details(Parent),
              send(F,destroy),
              send(Parent,expose), send(Parent,keyboard_focus,List),
              get(Parent,member,status,Status),
              format(atom(SavedMessage),'Saved: ~w',[N]), send(Status,selection,SavedMessage)),
             E, (object(F) -> report_error(F,E) ; report_error(Parent,E)))
    ; notice(F,'Budget must be a number such as 1500 or 1500.50 (no PHP or commas).') ).

photo_caption('', 'No photo selected (optional)') :- !.
photo_caption(Path,Caption) :-
    file_base_name(Path,Name), format(atom(Caption),'Photo: ~w',[Name]).

set_form_photo(Form,Path) :-
    set_value(Form,image_path,Path),
    send(Form,attribute,photo_path,Path), photo_caption(Path,Caption),
    get(Form,member,photo_status,Label), send(Label,selection,Caption).

choose_image(Form) :-
    ( getenv('USERPROFILE',Home), directory_file_path(Home,'Downloads',Downloads),
      exists_directory(Downloads) -> Start=Downloads ; Start='.' ),
    ( get(@finder,file,open,tuple('Images',chain(jpg,jpeg,png,bmp,gif)),Start,Path)
    -> ( catch(valid_photo(Path),_,fail)
       -> set_form_photo(Form,Path), notice(Form,'Photo selected. Click Save to keep it.')
       ; notice(Form,'Cannot read this image. Try another JPG, PNG, BMP or GIF file.') )
    ; true ).

% Accept Windows Explorer's Copy as path, including its surrounding quotes.
normalize_photo_path(Raw,Path) :-
    split_string(Raw,""," \t\r\n\"",[Trimmed]),
    string_codes(Trimmed,Codes), maplist(path_separator,Codes,Normalized),
    atom_codes(Path,Normalized).
path_separator(92,47) :- !.
path_separator(Code,Code).

form_photo_path(Form,Path) :-
    value(Form,image_path,Raw), normalize_photo_path(Raw,Path),
    get(Form,attribute,photo_path,Original),
    ( Path == '' -> true
    ; Path == Original -> true
    ; \+ exists_file(Path) -> throw(error(existence_error(file,Path),_))
    ; catch(valid_photo(Path),_,fail) -> true
    ; throw(error(domain_error(readable_image,Path),_)) ).

valid_photo(Path) :-
    exists_file(Path),
    setup_call_cleanup(new(Image,image(Path)),
                       (get(Image,size,Size),get(Size,width,W),get(Size,height,H),W>0,H>0),
                       send(Image,free)).

display_photo(D,Path) :-
    get(D,attribute,photo_panel,Panel), send(Panel,clear),
    photo_background(Panel),
    ( Path \== '', exists_file(Path), catch(draw_photo(Panel,Path),_,fail)
    -> true
    ; send(Panel,clear), photo_background(Panel),
      (Path == '' -> Caption='Add a photo using Edit selected' ; Caption='Photo unavailable - choose another image'),
      new(Hint,text(Caption)), send(Hint,font,font(helvetica,roman,11)),
      send(Hint,colour,colour('lakbay_forest')), send(Panel,display,Hint,point(12,48)) ),
    send(Panel,position,point(535,283)).

photo_background(Panel) :-
    new(Background,box(408,120)), send(Background,pen,0),
    send(Background,fill_pattern,colour(lakbay_pale)),
    send(Panel,display,Background,point(0,0)).

draw_photo(Panel,Path) :-
    thumbnail_file(Path,Preview),
    new(Image,image(Preview)),
    get(Image,size,Size), get(Size,width,W), get(Size,height,H),
    X is (408-W)//2, Y is (120-H)//2,
    new(Bitmap,bitmap(Image)),
    send(Bitmap,name,destination_photo),
    send(Bitmap,recogniser,click_gesture(left,'',single,message(@prolog,open_photo,Path))),
    send(Panel,display,Bitmap,point(X,Y)).

open_photo(Path) :-
    catch((build_photo_viewer(Path,Viewer), send(Viewer,open),
           send(Viewer,status,full_screen)),
          Error, (message_to_string(Error,Message),send(@display,inform,'%s',Message))).

build_photo_viewer(Path,Viewer) :-
    get(@display,size,Screen),get(Screen,width,ScreenWidth),get(Screen,height,ScreenHeight),
    MaxWidth is max(200,ScreenWidth-80), MaxHeight is max(150,ScreenHeight-120),
    format(atom(Suffix),'.large-~dx~d.bmp',[MaxWidth,MaxHeight]),
    atom_concat(Path,Suffix,Preview),
    resized_photo_file(Path,Preview,MaxWidth,MaxHeight),
    new(Image,image(Preview)),
    new(Viewer,dialog('Destination photo - enlarged view')),
    send(Viewer,background,colour(lakbay_background)),
    ViewerWidth is MaxWidth+40, ViewerHeight is MaxHeight+80,
    send(Viewer,size,size(ViewerWidth,ViewerHeight)),
    get(Image,size,ImageSize),get(ImageSize,width,IW),get(ImageSize,height,IH),
    X is 20+(MaxWidth-IW)//2,Y is 20+(MaxHeight-IH)//2,
    send(Viewer,display,bitmap(Image),point(X,Y)),
    ButtonY is MaxHeight+35,
    action(Viewer,close_photo,'Close photo',message(Viewer,destroy),20,ButtonY).

% XPCE's image scaling is not implemented on this Windows build.
% Cache a fitted BMP using the Windows image library, without changing the original.
thumbnail_file(Path,Preview) :-
    % Versioned name bypasses the 1x1 previews produced by the old resizer.
    atom_concat(Path,'.thumb-v2.bmp',Preview),
    resized_photo_file(Path,Preview,408,120).

resized_photo_file(Path,Preview,MaxWidth,MaxHeight) :-
    (exists_file(Preview) -> true
    ; photo_resize_script(Script),
      atom_number(WidthArg,MaxWidth),atom_number(HeightArg,MaxHeight),
      process_create(path(powershell),
          ['-NoProfile','-NonInteractive','-WindowStyle','Hidden','-ExecutionPolicy','Bypass',
           '-File',Script,'-Source',Path,'-Destination',Preview,
           '-MaxWidth',WidthArg,'-MaxHeight',HeightArg],
          [process(Process),window(false),stdout(null),stderr(null)]),
      process_wait(Process,exit(0)), exists_file(Preview)).

delete_selected(D) :-
    ( selected(D,Id)
    -> destination(Id,N,_,_,_,_,_,_),
       ( send(@display, confirm, 'Delete "%s"?', N)
       -> catch((delete_destination(Id), refresh(D)), E, report_error(D,E))
       ; true )
    ; notice(D,'Select a destination first.') ).

