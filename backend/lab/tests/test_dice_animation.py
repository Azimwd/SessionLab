from lab.api.dmhub_cards import animation_dice


def test_animation_only_exports_committed_faces_and_kept_d20():
    data = {'secret': 'never-export', 'parts': [
        {'roll': {'mode':'advantage','chosen':19,'values':[19,19],'total':24},
         'damage': {'terms':[{'sides':8,'values':[3,7]},{'constant':4}]},
         'upcast': [{'terms':[{'sides':6,'values':[5]}]}],
         'effects':[{'roll':{'terms':[{'sides':4,'values':[2]}]}}]}]}
    values = animation_dice(data)
    assert [d['value'] for d in values] == [19,19,3,7,5,2]
    assert [d['kept'] for d in values[:2]] == [True,False]
    assert 'never-export' not in str(values)
    assert all(set(d) == {'sides','value','kept','label'} for d in values)


def test_animation_rejects_invalid_faces_and_bounds_visual_payload():
    assert animation_dice({'roll':{'terms':[{'sides':6,'values':[True,0,7,3]}]}}) == [
        {'sides':6,'value':3,'kept':True,'label':'Бросок'}]
    assert len(animation_dice({'damage':{'terms':[{'sides':6,'values':[4]*300}]}})) == 200
