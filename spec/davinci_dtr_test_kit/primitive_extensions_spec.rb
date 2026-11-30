require 'davinci_dtr_test_kit/cross_suite/primitive_extensions'

RSpec.describe DaVinciDTRTestKit::PrimitiveExtensions do
  let(:xhtml) do
    { 'extension' => [{ 'url' => 'http://hl7.org/fhir/StructureDefinition/rendering-xhtml',
                        'valueString' => '<div xmlns="http://www.w3.org/1999/xhtml">Is this <b>correct</b>?</div>' }] }
  end

  let(:template) do
    { 'resourceType' => 'Parameters',
      'parameter' => [
        { 'name' => 'Left out', 'resource' => { 'resourceType' => 'Bundle', 'type' => 'collection' } },
        { 'name' => 'PackageBundle',
          'resource' => {
            'resourceType' => 'Bundle', 'type' => 'collection',
            'entry' => [{ 'fullUrl' => 'urn:uuid:1',
                          'resource' => { 'resourceType' => 'Questionnaire', 'id' => 'q',
                                          'item' => [{ 'linkId' => '1', 'text' => 'Correct?', '_text' => xhtml,
                                                       'answerOption' => [{ 'valueString' => 'Yes',
                                                                            '_valueString' => xhtml }] }] } }]
          } }
      ] }
  end

  # The template as the endpoint sends it: parsed by the FHIR models (no "_" members), one parameter left out.
  let(:response) do
    parsed = JSON.parse(template.to_json)
    parsed['parameter'].shift
    item = parsed.dig('parameter', 0, 'resource', 'entry', 0, 'resource', 'item', 0)
    item.delete('_text')
    item['answerOption'][0].delete('_valueString')
    parsed
  end

  it 'puts back the extensions of primitive values the template had, where the response has the value' do
    restored = described_class.restore(response, template)
    item = restored.dig('parameter', 0, 'resource', 'entry', 0, 'resource', 'item', 0)

    expect(item['_text']).to eq(xhtml)
    expect(item.dig('answerOption', 0, '_valueString')).to eq(xhtml)
  end

  it 'changes nothing else, and adds nothing where the value is gone' do
    item = response.dig('parameter', 0, 'resource', 'entry', 0, 'resource', 'item', 0)
    item.delete('text')
    item['answerOption'][0]['valueString'] = 'Changed by a token'
    before = JSON.parse(response.to_json)

    restored = described_class.restore(response, template)
    item = restored.dig('parameter', 0, 'resource', 'entry', 0, 'resource', 'item', 0)

    expect(item).not_to have_key('_text')
    expect(item.dig('answerOption', 0, 'valueString')).to eq('Changed by a token')
    expect(item.dig('answerOption', 0, '_valueString')).to eq(xhtml)
    item['answerOption'][0].delete('_valueString')
    expect(restored).to eq(before)
  end
end
