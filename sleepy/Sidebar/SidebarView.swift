//
//  SidebarView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 29/5/26.
//

import SwiftUI

struct SidebarView: View {
    @Namespace private var namespace
    @State private var isExpanded: Bool = false
    @State private var tintColor: Color = .blue
    @Binding var folderTabSelected: Bool
    @Binding var aiTabSelected: Bool
    var body: some View {
        VStack {
            GlassEffectContainer {
                VStack {
                    Button {
                        folderTabSelected = true
                        aiTabSelected = false
                    }label: {
                        Image(systemName: "folder.fill")
                            .frame(width: 50, height: 50)
                            .clipShape(Circle())
                            .font(.system(size: 22))
                            .glassEffect()
                            .glassEffectUnion(id: "sidebar", namespace: namespace)
                    }
                    .tint(folderTabSelected ? tintColor : .white)
                    .frame(width: 50, height: 50)
                    .clipShape(Circle())
                    .font(.system(size: 22))
                    if isExpanded {
                        Button {
                            folderTabSelected = false
                            aiTabSelected = true
                        }label: {
                            Image(systemName: "sparkles.2")
                                .frame(width: 50, height: 50)
                                .font(.system(size: 22))
                                .glassEffect()
                                .glassEffectUnion(id: "sidebar", namespace: namespace)
                        }
                        .tint(aiTabSelected ? tintColor : .white)
                        .frame(width: 50, height: 50)
                        .clipShape(Circle())
                        .font(.system(size: 22))
                    }
                    Spacer()
                }
            }
            GlassEffectContainer {
                VStack {
                    Spacer()
                    Button {
                        
                    }label: {
                        Image(systemName: "person.circle")
                            .frame(width: 50, height: 50)
                            .clipShape(Circle())
                            .font(.system(size: 22))
                            .glassEffect()
                            .glassEffectUnion(id: "sidebar", namespace: namespace)
                    }
                    .frame(width: 50, height: 50)
                    .clipShape(Circle())
                    .font(.system(size: 22))
                    if isExpanded {
                        Button {
                            
                        }label: {
                            Image(systemName: "gearshape.fill")
                                .frame(width: 50, height: 50)
                                .font(.system(size: 22))
                                .glassEffect()
                                .glassEffectUnion(id: "sidebar", namespace: namespace)
                        }
                        .frame(width: 50, height: 50)
                        .clipShape(Circle())
                        .font(.system(size: 22))
                    }
                }
            }
        }
        .padding(.vertical)
        .onAppear {
            withAnimation {
                isExpanded = true
            }
        }
    }
}

#Preview {
    SidebarView(folderTabSelected: .constant(true), aiTabSelected: .constant(false))
}
