$form={
  title => 'Promo (сервис для оптимизаторов)',
  work_table => 'promo',
  work_table_id => 'id',
  make_delete=>0,
  not_create=>1,
  read_only=>1,
  header_field=>'title',
  default_find_filter => 'url,title',
  GROUP_BY=>'wt.id',
 
  events=>{
    permissions=>sub{
      if($form->{manager}->{login} eq 'admin'){
        $form->{read_only}=0;
        $form->{not_create}=0;
        $form->{make_delete}=1;
      }
      foreach my $f (@{$form->{fields}}){
        $f->{filter_on}=1
      }
    },
    after_save=>sub{
    }
  },
  QUERY_SEARCH_TABLES=>[
    {t=>'promo',a=>'wt'},
    
  ],
  unique_keys=>[['url']],
  # on_filters=>[
  #   {name=>'header',value=>''},
  #   {name=>'anons'},
  #   {name=>'tags'},
  #   {name=>'enabled',value=>[]},
  # ],
  search_on_load=>0,
  fields =>
  [
    {
      description=>'url',
      name=>'url',
      type=>'text',
    },
    {
      description=>'title',
      name=>'title',
      type=>'text',
    },
    {
      description=>'description',
      name=>'description',
      type=>'textarea',
    },
    {
      description=>'keywords',
      name=>'keywords',
      type=>'textarea',
    },
    {
      description=>'h1',
      name=>'h1',
      type=>'textarea',
    },
  ]
};
