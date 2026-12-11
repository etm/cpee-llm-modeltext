# This file is part of CPEE-LLM-MODELTEXT.
#
# CPEE-LLM-MODELTEXT is free software: you can redistribute it and/or
# modify it under the terms of the GNU General Public License as published
# by the Free Software Foundation, either version 3 of the License, or (at
# your option) any later version.
#
# CPEE-LLM-MODELTEXT is distributed in the hope that it will be useful, but
# WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU General
# Public License for more details.
#
# You should have received a copy of the GNU General Public License along
# with CPEE-LLM-MODELTEXT (file LICENSE in the main directory). If not, see
# <http://www.gnu.org/licenses/>.

require 'riddl/server'
require 'riddl/client'
require 'json'
require 'xml/smart'
require 'cpee/transformation/transformer'
require 'cpee/transformation/cpee'
require 'cpee/transformation/mermaid'
require 'cpee/transformation/text-bf'
require 'cpee/transformation/text-df-PO-reduced'
require 'cpee/transformation/text-df-PO-extended'

module CPEE
  module LLM
    module Modeltext
      SERVER = File.expand_path(File.join(__dir__,'implementation.xml'))
      USED_TOKENS_HEADER = 'CPEE-LLM-Used-Tokens'

      class ModelText < Riddl::Implementation #{{{
        def used_tokens(tokens)
          t = Array(tokens).first.to_s
          @headers << Riddl::Header.new(USED_TOKENS_HEADER, "input=#{t[/input=(\d+)/,1].to_i}, output=#{t[/output=(\d+)/,1].to_i}")
          @headers << Riddl::Header.new('Access-Control-Expose-Headers', USED_TOKENS_HEADER)
        end

        def transform(cpee,target)
          model = CPEE::Transformation::Source::CPEE.new(cpee)
          trans = CPEE::Transformation::Transformer.new(model)
          trans.build_traces
          trans.build_tree(false)
          trans.generate_model(target)
        end

        def describe(dslx,llm)
          status, res, rheaders = Riddl::Client.new(@a[0][:text_llm_endpoint]).post([
            Riddl::Parameter::Complex.new('rpst_xml', 'text/xml', dslx),
            Riddl::Parameter::Complex.new('llm', 'text/plain', llm)
          ])
          used_tokens((rheaders || {})['CPEE_LLM_USED_TOKENS'])
          raw = res.first.value
          raw = raw.read if raw.respond_to?(:read)
          result = JSON.parse(raw)
          if status < 200 || status >= 300 || result['error']
            @status = 502
            return (result['error'] || raw).to_s
          end
          result['output_text'].to_s
        end

        def response
          target = @a[1]
          llm    = @p.find { |p| p.name == 'llm' }.value.read.force_encoding('UTF-8').scrub
          dslx   = @p.find { |p| p.name == 'dslx' }.value.read.force_encoding('UTF-8').scrub

          begin
            doc = XML::Smart.string(dslx)
          rescue Exception => e
            @status = 400
            return Riddl::Parameter::Complex.new('response', 'text/plain', e.message)
          end

          if doc.root.empty?
            used_tokens('input=0, output=0')
            return Riddl::Parameter::Complex.new('response', 'text/plain', 'The process model is empty.')
          end

          if target == :llm
            text = describe(dslx,llm)
          else
            used_tokens('input=0, output=0')
            begin
              text = transform(dslx,target)
            rescue Exception => e
              @status = 500
              return Riddl::Parameter::Complex.new('response', 'text/plain', e.message)
            end
          end

          Riddl::Parameter::Complex.new('response', 'text/plain', text)
        end
      end #}}}

      def self::implementation(opts)
        opts[:text_llm_endpoint] ||= 'http://localhost:9305/text/llm/'

        Proc.new do
          on resource do
            on resource 'poe' do
              run ModelText, opts, CPEE::Transformation::Target::Text_df_PO_extended if put 'textin'
            end
            on resource 'por' do
              run ModelText, opts, CPEE::Transformation::Target::Text_df_PO_reduced if put 'textin'
            end
            on resource 'bf' do
              run ModelText, opts, CPEE::Transformation::Target::Text_bf if put 'textin'
            end
            on resource 'mermaid' do
              run ModelText, opts, CPEE::Transformation::Target::Mermaid if put 'textin'
            end
            on resource 'llm' do
              run ModelText, opts, :llm if put 'textin'
            end
          end
        end
      end
    end
  end
end
